import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_platform_interface/youtube_player_platform_interface.dart';
import 'package:anime_list/constants.dart';
import 'package:anime_list/main.dart' show MyApp, navigatorKey;
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/anime_database_provider.dart';
import 'package:anime_list/providers/connectivity_provider.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/providers/hitokoto_provider.dart';
import 'package:anime_list/screens/anime/anime_detail_screen.dart';
import 'package:anime_list/screens/favorite/favorite_main_screen.dart';
import 'package:anime_list/screens/setting/setting_main_screen.dart';
import 'package:anime_list/services/preferences_service.dart';
import 'package:anime_list/widgets/anime/anime_card.dart';
import 'package:anime_list/widgets/anime/anime_list.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import 'helpers/test_helpers.dart';

class FakePlayerPlatform extends YoutubePlayerPlatform {
  final hosts = <FakePlayerHost>[];

  @override
  Future<YoutubePlayerHost> createHost(YoutubeHostParams params) async {
    final host = FakePlayerHost();
    hosts.add(host);
    return host;
  }
}

final class FakePlayerHost extends BridgeHost {
  /// 送給播放器的指令
  final commands = <String>[];

  void emit(String json) => receiveFromPage(json);

  @override
  bool get supportsElementControl => false;

  @override
  void sendToPage(String json) => commands.add(json);

  @override
  void setBackgroundColor(Color color) {}

  @override
  void exitFullscreen() {}

  @override
  void disposeNative() {}

  @override
  Widget buildView({
    Set<Factory<OneSequenceGestureRecognizer>> gestureRecognizers = const {},
  }) => const FakePlayerView();
}

class FakePlayerView extends StatefulWidget {
  const FakePlayerView({super.key});

  @override
  State<FakePlayerView> createState() => _FakePlayerViewState();
}

class _FakePlayerViewState extends State<FakePlayerView> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// 三鍵導航列的高度
const double _navigationBarHeight = 48;

const _realRoboto = 'RealRoboto';

const _phone = Size(411, 923);
const _smallPhone = Size(360, 640);
const _tabletLandscape = Size(1280, 800);

void main() {
  final longItem = makeItem().copyWith(description: '簡介' * 400);
  final itemWithPv = longItem.copyWith(pv: 'https://youtu.be/1EeNEWgRKVE');

  late FakePlayerPlatform playerPlatform;

  // 測試預設字型的每個字都是正方形，比真機寬約一倍，會誤判播放器的時間列放不下。
  // 真的 Roboto 沒有中文字，所以只給時間列用
  setUpAll(() async {
    final font = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts/Roboto-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader(_realRoboto)
          ..addFont(Future.value(ByteData.sublistView(font))))
        .load();
  });

  setUp(() {
    YoutubePlayerPlatform.instance = playerPlatform = FakePlayerPlatform();
    mockMethodChannel('plugins.flutter.io/path_provider', (_) async => '.');
  });

  void useScreen(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(bottom: _navigationBarHeight);
    addTearDown(tester.view.reset);
  }

  Future<void> pumpDetail(WidgetTester tester, AnimeItem item) => pumpScreen(
    tester,
    containerWith(InMemoryAnimeDatabase()),
    Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final timerStyle = theme.textTheme.labelMedium?.copyWith(
          fontFamily: _realRoboto,
        );
        return Theme(
          data: theme.copyWith(
            extensions: [YoutubePlayerTheme(timerStyle: timerStyle)],
          ),
          child: AnimeDetailScreen(animeItem: item),
        );
      },
    ),
  );

  Future<void> scrollToEnd(WidgetTester tester, Finder finder) async {
    await tester.fling(finder, const Offset(0, -3000), 5000);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  /// 包住 [content] 的捲動區
  Finder scrollAreaOf(Finder content) =>
      find.ancestor(of: content, matching: find.byType(SingleChildScrollView));

  for (final (header, item) in [('PV', itemWithPv), ('封面', longItem)]) {
    testWidgets('頂部為$header時，只有簡介會捲動', (tester) async {
      useScreen(tester, _phone);
      await pumpDetail(tester, item);
      final description = find.text(item.description);
      final fixed = [
        find.widgetWithText(InkWell, item.name),
        find.text(item.originalName),
        find.text('季度: ${item.season}'),
      ];
      final fixedTops = [for (final f in fixed) tester.getTopLeft(f).dy];
      final descriptionTop = tester.getTopLeft(description).dy;

      // 從簡介或名稱拖曳，固定的部分都不會動
      await tester.dragFrom(
        Offset(_phone.width / 2, descriptionTop + 100),
        const Offset(0, -100),
      );
      await tester.pump();
      final scrolledTop = tester.getTopLeft(description).dy;
      await tester.drag(fixed.first, const Offset(0, -100));
      await tester.pump();

      expect(scrolledTop, lessThan(descriptionTop));
      expect(tester.getTopLeft(description).dy, scrolledTop);
      expect([for (final f in fixed) tester.getTopLeft(f).dy], fixedTops);
      // 實體鍵盤的 PageDown 只能對應一個主要捲動區
      expect(
        PrimaryScrollController.of(
          tester.element(find.byType(AnimeDetailScreen)),
        ).positions,
        hasLength(1),
      );
      await disposeScreen(tester);
    });

    testWidgets('頂部為$header時，簡介最後一行不會被導航列遮住', (tester) async {
      useScreen(tester, _phone);
      await pumpDetail(tester, item);

      await scrollToEnd(tester, scrollAreaOf(find.text(item.description)));

      expect(
        tester.getRect(find.text(item.description)).bottom,
        lessThanOrEqualTo(_phone.height - _navigationBarHeight),
      );
      await disposeScreen(tester);
    });

    testWidgets('頂部為$header時，小螢幕放大字級仍可捲動看完內容', (tester) async {
      useScreen(tester, _smallPhone);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpDetail(tester, item);
      final info = scrollAreaOf(find.text('季度: ${item.season}'));
      final description = scrollAreaOf(find.text(item.description));

      expect(tester.takeException(), isNull);
      // 固定區放不下時可自行捲動，簡介仍保有空間
      final infoScroll = tester.state<ScrollableState>(
        find.descendant(of: info, matching: find.byType(Scrollable)),
      );
      expect(infoScroll.position.maxScrollExtent, greaterThan(0));
      await scrollToEnd(tester, info);
      expect(
        tester.getRect(find.text('季度: ${item.season}')).bottom,
        lessThanOrEqualTo(tester.getRect(info).bottom),
      );
      expect(
        tester.getSize(description).height - _navigationBarHeight,
        greaterThan(80),
      );

      await scrollToEnd(tester, description);
      expect(
        tester.getRect(find.text(item.description)).bottom,
        lessThanOrEqualTo(_smallPhone.height - _navigationBarHeight),
      );
      await disposeScreen(tester);
    });
  }

  testWidgets('有 PV 才顯示查看封面按鈕', (tester) async {
    useScreen(tester, _phone);
    await pumpDetail(tester, itemWithPv);
    expect(find.byType(YoutubePlayer), findsOneWidget);
    expect(find.text('查看封面'), findsOneWidget);

    await disposeScreen(tester);
    await pumpDetail(tester, longItem);
    expect(find.byType(YoutubePlayer), findsNothing);
    expect(find.text('查看封面'), findsNothing);
    await disposeScreen(tester);
  });

  testWidgets('平板橫放時，PV 下方仍看得到名稱與簡介', (tester) async {
    useScreen(tester, _tabletLandscape.flipped);
    await pumpDetail(tester, itemWithPv);

    tester.view.physicalSize = _tabletLandscape;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AppBar).hitTestable(), findsOneWidget);
    expect(find.text(itemWithPv.name).hitTestable(), findsWidgets);
    expect(
      tester.getSize(find.byType(FakePlayerView)).height,
      lessThanOrEqualTo(_tabletLandscape.height / 2),
    );
    expect(
      tester.getSize(scrollAreaOf(find.text(itemWithPv.description))).height,
      greaterThan(100),
    );
    await disposeScreen(tester);
  });

  testWidgets('PV 播完後回到開頭並暫停，不停在推薦影片', (tester) async {
    useScreen(tester, _phone);
    await pumpDetail(tester, itemWithPv);
    await tester.pump();
    final host = playerPlatform.hosts.single..emit('{"e":"ready"}');
    await tester.pump(const Duration(milliseconds: 10));

    host.emit('{"e":"state","d":{"s":0}}');
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));

    expect(host.commands, [
      contains('"seekTo","a":[0'),
      contains('"pauseVideo"'),
    ]);
    await disposeScreen(tester);
  });

  final manyItems = [for (var i = 0; i < 8; i++) makeItem(name: '作品$i')];

  late bool barsHidden;
  late List<Object?> orientations;

  /// 依 Android 9 以下的行為：edgeToEdge 會被忽略，不會叫回系統列
  void trackSystemUi(WidgetTester tester) {
    barsHidden = false;
    orientations = [];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'SystemChrome.setEnabledSystemUIMode':
          if ((call.arguments as String).contains('immersive')) {
            barsHidden = true;
          }
        case 'SystemChrome.setEnabledSystemUIOverlays':
          barsHidden = (call.arguments as List).length < 2;
        case 'SystemChrome.setPreferredOrientations':
          orientations = call.arguments as List;
      }
      return null;
    });
    addTearDown(
      () =>
          messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  final portrait = [for (final o in appOrientations) o.toString()];

  group('全螢幕看 PV', () {
    Future<void> enterFullScreen(WidgetTester tester) async {
      await tester.tap(find.byType(FullscreenButton));
      await tester.pumpAndSettle();
      expect(barsHidden, isTrue);
      expect(orientations, contains('DeviceOrientation.landscapeLeft'));
    }

    testWidgets('按返回鍵離開後，系統列回來並鎖回直向', (tester) async {
      trackSystemUi(tester);
      useScreen(tester, _phone);
      await pumpDetail(tester, itemWithPv);
      await tester.pump();
      final player = tester.state(find.byType(FakePlayerView));

      await enterFullScreen(tester);
      expect(find.byType(AppBar).hitTestable(), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(AppBar).hitTestable(), findsOneWidget);
      expect(barsHidden, isFalse);
      expect(orientations, portrait);
      // 沿用同一個播放器，影片不會重新載入
      expect(tester.state(find.byType(FakePlayerView)), same(player));
      await disposeScreen(tester);
    });

    testWidgets('全螢幕中直接離開頁面，系統列回來並鎖回直向', (tester) async {
      trackSystemUi(tester);
      useScreen(tester, _phone);
      await pumpDetail(tester, itemWithPv);
      await tester.pump();
      await enterFullScreen(tester);

      await disposeScreen(tester);

      expect(barsHidden, isFalse);
      expect(orientations, portrait);
    });
  });

  group('看封面', () {
    late StreamController<ConnectivityResult> connectivity;

    /// 啟動整個 App 並開啟詳細頁的封面圖
    Future<void> openCover(WidgetTester tester) async {
      trackSystemUi(tester);
      useScreen(tester, _phone);
      SharedPreferences.setMockInitialValues({});
      mockMethodChannel(
        'dev.fluttercommunity.plus/connectivity',
        (_) async => ['wifi'],
      );
      final preferences = PreferencesService();
      await preferences.init();
      connectivity = StreamController();
      addTearDown(connectivity.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(preferences),
            animeDatabaseServiceProvider.overrideWithValue(
              InMemoryAnimeDatabase(),
            ),
            hitokotoProvider.overrideWith((ref) => null),
            connectivityProvider.overrideWith((ref) => connectivity.stream),
          ],
          child: const MyApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      unawaited(
        navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => AnimeDetailScreen(animeItem: itemWithPv),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('查看封面'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(barsHidden, isTrue);
    }

    testWidgets('關閉後回到詳細頁，系統列回來', (tester) async {
      await openCover(tester);

      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byTooltip('Close'), findsNothing);
      expect(find.text('查看封面'), findsOneWidget);
      expect(barsHidden, isFalse);
      await disposeScreen(tester);
    });

    testWidgets('看到一半斷線時，系統列也會回來', (tester) async {
      await openCover(tester);

      connectivity.add(ConnectivityResult.none);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('無網路連接'), findsOneWidget);
      expect(find.byTooltip('Close'), findsNothing);
      expect(barsHidden, isFalse);
      await disposeScreen(tester);
    });
  });

  testWidgets('收藏清單最後一張卡片不會被導航列遮住', (tester) async {
    useScreen(tester, _phone);
    final container = containerWith(InMemoryAnimeDatabase(manyItems));
    await container.read(favoriteProvider.future);
    await pumpScreen(tester, container, const FavoriteMainScreen());

    await scrollToEnd(tester, find.byType(AnimeList));

    expect(
      tester.getRect(find.byType(AnimeCard).last).bottom,
      lessThanOrEqualTo(_phone.height - _navigationBarHeight),
    );
    await disposeScreen(tester);
  });

  testWidgets('放大字級時，設定頁最後一行不會被導航列遮住', (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockMethodChannel(
      'dev.fluttercommunity.plus/package_info',
      (_) async => {
        'appName': 'Anime List',
        'packageName': 'com.gusty.anime_list',
        'version': '1.0.0',
        'buildNumber': '1',
      },
    );
    final preferences = PreferencesService();
    await preferences.init();
    final container = ProviderContainer(
      overrides: [preferencesServiceProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    useScreen(tester, _smallPhone);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpScreen(tester, container, const SettingMainScreen());

    await scrollToEnd(tester, find.byType(ListView));

    expect(
      tester.getRect(find.byType(Card).last).bottom,
      lessThanOrEqualTo(_smallPhone.height - _navigationBarHeight),
    );
    await disposeScreen(tester);
  });

  testWidgets('季番清單下方已有季節列，不會重複留白', (tester) async {
    useScreen(tester, _phone);
    const barHeight = 100.0;
    await pumpScreen(
      tester,
      containerWith(InMemoryAnimeDatabase()),
      Scaffold(
        body: AnimeList(animeList: manyItems),
        bottomNavigationBar: const SizedBox(height: barHeight),
      ),
    );

    await scrollToEnd(tester, find.byType(AnimeList));

    final gap =
        _phone.height -
        barHeight -
        tester.getRect(find.byType(AnimeCard).last).bottom;
    expect(gap, inInclusiveRange(0, 16));
    await disposeScreen(tester);
  });
}
