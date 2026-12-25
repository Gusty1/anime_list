import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anime_list/main.dart' show lightTheme, navigatorKey;
import 'package:anime_list/providers/anime_database_provider.dart';
import 'package:anime_list/providers/anime_list_provider.dart';
import 'package:anime_list/providers/api_provider.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/providers/theme_provider.dart';
import 'package:anime_list/providers/year_month_provider.dart';
import 'package:anime_list/screens/anime/anime_detail_screen.dart';
import 'package:anime_list/screens/anime/anime_list_screen.dart';
import 'package:anime_list/screens/favorite/favorite_main_screen.dart';
import 'package:anime_list/screens/setting/setting_main_screen.dart';
import 'package:anime_list/services/api_service.dart';
import 'package:anime_list/services/preferences_service.dart';
import 'package:anime_list/widgets/anime/anime_card.dart';
import 'package:anime_list/widgets/anime/anime_list.dart';
import 'package:anime_list/widgets/install_update_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_helpers.dart';

void main() {
  late List<String> toasts;

  setUp(() {
    toasts = mockToast();
    mockMethodChannel('plugins.flutter.io/path_provider', (_) async => '.');
  });

  testWidgets('從收藏進入詳細頁，取消再收藏不會寫壞日期', (tester) async {
    final item = makeItem(date: '2025/4/5');
    final database = InMemoryAnimeDatabase([item]);
    final container = containerWith(database);
    await container.read(favoriteProvider.future);
    await pumpScreen(tester, container, AnimeDetailScreen(animeItem: item));

    await tester.tap(find.byTooltip('取消收藏'));
    await tester.pump();
    await tester.pump();
    expect(database.rows, isEmpty);

    await tester.tap(find.byTooltip('收藏動漫'));
    await tester.pump();
    await tester.pump();

    expect(database.rows.values.single.date, '2025/4/5');
    expect(toasts, ['取消收藏成功', '收藏成功']);
    await disposeScreen(tester);
  });

  testWidgets('搜尋收藏只過濾畫面，不影響其他作品的收藏狀態', (tester) async {
    final first = makeItem(name: '葬送的芙莉蓮');
    final second = makeItem(name: '藥師少女的獨語');
    final container = containerWith(InMemoryAnimeDatabase([first, second]));
    await pumpScreen(tester, container, const FavoriteMainScreen());
    expect(find.byType(AnimeCard), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), '芙莉蓮');
    await tester.pump();

    expect(find.byType(AnimeCard), findsOneWidget);
    expect(container.read(favoriteKeysProvider), {first.key, second.key});

    await tester.enterText(find.byType(TextField), '沒有這部');
    await tester.pump();
    expect(find.text('找不到符合條件的動漫'), findsOneWidget);

    await tester.tap(find.byTooltip('清除搜尋'));
    await tester.pump();
    expect(find.byType(AnimeCard), findsNWidgets(2));
    expect(find.byTooltip('清除搜尋'), findsNothing);
    await disposeScreen(tester);
  });

  testWidgets('下拉重新整理收藏時，搜尋字與清單一起重設', (tester) async {
    final database = InMemoryAnimeDatabase([
      makeItem(name: 'A'),
      makeItem(name: 'B'),
    ]);
    final container = containerWith(database);
    await pumpScreen(tester, container, const FavoriteMainScreen());
    await tester.enterText(find.byType(TextField), 'A');
    await tester.pump();
    await database.insertAnimeItem(makeItem(name: 'C'));

    await tester.fling(find.byType(AnimeCard), const Offset(0, 400), 1000);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(await container.read(favoriteProvider.future), hasLength(3));
    expect(find.byType(AnimeCard), findsAtLeastNWidgets(2));
    expect(find.widgetWithText(TextField, 'A'), findsNothing);
    await disposeScreen(tester);
  });

  testWidgets('收藏載入失敗時可以重試', (tester) async {
    final database = InMemoryAnimeDatabase([makeItem()])..readFails = true;
    await pumpScreen(
      tester,
      containerWith(database),
      const FavoriteMainScreen(),
    );
    expect(find.textContaining('disk error'), findsNothing);

    database.readFails = false;
    await tester.tap(find.text('重新載入'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(AnimeCard), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('在收藏頁取消收藏，卡片消失並顯示提示', (tester) async {
    final container = containerWith(InMemoryAnimeDatabase([makeItem()]));
    await pumpScreen(tester, container, const FavoriteMainScreen());

    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pump();
    await tester.pump();

    expect(find.text('尚未收藏任何動漫'), findsOneWidget);
    expect(toasts, ['取消收藏成功']);
    await disposeScreen(tester);
  });

  testWidgets('寫入失敗時告知使用者，愛心維持未收藏', (tester) async {
    final database = InMemoryAnimeDatabase()..writeFails = true;
    final container = containerWith(database);
    await pumpScreen(tester, container, AnimeCard(animeItem: makeItem()));

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();

    expect(toasts, ['發生錯誤']);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('愛心圖示以外、48dp 以內的範圍也能收藏', (tester) async {
    final database = InMemoryAnimeDatabase();
    final container = containerWith(database);
    await pumpScreen(tester, container, AnimeCard(animeItem: makeItem()));
    final button = find.byTooltip('收藏動漫');
    expect(tester.getSize(button), const Size(48, 48));

    await tester.tapAt(tester.getBottomLeft(button) + const Offset(3, -3));
    await tester.pump();
    await tester.pump();

    expect(database.rows, hasLength(1));
    expect(find.byTooltip('取消收藏'), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('收藏一部作品時，只重繪那一張卡片', (tester) async {
    final items = [makeItem(name: 'A'), makeItem(name: 'B')];
    final container = containerWith(InMemoryAnimeDatabase());
    await pumpScreen(tester, container, AnimeList(animeList: items));

    final rebuilt = <String>{};
    debugOnRebuildDirtyWidget = (element, _) {
      final widget = element.widget;
      if (widget is AnimeCard) rebuilt.add(widget.animeItem.name);
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.tap(find.byTooltip('收藏動漫').first);
    await tester.pump();
    await tester.pump();
    debugOnRebuildDirtyWidget = null;

    expect(rebuilt, {'A'});
    await disposeScreen(tester);
  });

  testWidgets('卡片封面依顯示高度解碼，不載入原始尺寸', (tester) async {
    final container = containerWith(InMemoryAnimeDatabase());
    await pumpScreen(tester, container, AnimeCard(animeItem: makeItem()));

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    final displayHeight =
        tester.getSize(find.byType(CachedNetworkImage)).height;
    expect(image.memCacheHeight, displayHeight * tester.view.devicePixelRatio);
    expect(image.memCacheWidth, isNull, reason: '同時指定寬高會讓圖片變形');
    await disposeScreen(tester);
  });

  group('安裝更新提示', () {
    testWidgets('選擇立即重啟才會安裝', (tester) async {
      var installCount = 0;
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigatorKey, home: const SizedBox()),
      );

      showInstallUpdateDialog(() async => installCount++);
      await tester.pumpAndSettle();
      await tester.tap(find.text('稍後'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(installCount, 0);

      showInstallUpdateDialog(() async => installCount++);
      await tester.pumpAndSettle();
      await tester.tap(find.text('立即重啟'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(installCount, 1);
    });

    testWidgets('安裝失敗時告知使用者', (tester) async {
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navigatorKey, home: const SizedBox()),
      );

      showInstallUpdateDialog(() async => throw Exception('no activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('立即重啟'));
      await tester.pumpAndSettle();

      expect(toasts, ['更新安裝失敗，請稍後再試']);
      await disposeScreen(tester);
    });
  });

  testWidgets('清單卡片只顯示月日，與原本相同', (tester) async {
    final container = containerWith(InMemoryAnimeDatabase());
    await pumpScreen(tester, container, AnimeCard(animeItem: makeItem()));

    expect(find.text('首播時間: 4/5 23:00'), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('尚未公布的季番以中性文字說明，不顯示為錯誤', (tester) async {
    final dio =
        Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest:
                  (options, handler) => handler.reject(
                    DioException.badResponse(
                      statusCode: 404,
                      requestOptions: options,
                      response: Response(
                        requestOptions: options,
                        statusCode: 404,
                      ),
                    ),
                  ),
            ),
          );
    final container = ProviderContainer(
      overrides: [apiServiceProvider.overrideWithValue(ApiService(dio: dio))],
    );
    addTearDown(container.dispose);
    await pumpScreen(tester, container, const AnimeListScreen(year: '2099'));
    await tester.pump(const Duration(seconds: 1));

    final message = tester.widget<Text>(find.text('尚未公布'));
    expect(message.style?.color, isNot(lightTheme.colorScheme.error));
    await disposeScreen(tester);
  });

  testWidgets('換季重新載入後仍停在原本選的星期', (tester) async {
    final dio =
        Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest:
                  (options, handler) => handler.resolve(
                    Response(
                      requestOptions: options,
                      statusCode: 200,
                      data: [makeItem(date: '1/5').toJson()],
                    ),
                  ),
            ),
          );
    final container = ProviderContainer(
      overrides: [
        apiServiceProvider.overrideWithValue(ApiService(dio: dio)),
        animeDatabaseServiceProvider.overrideWithValue(InMemoryAnimeDatabase()),
      ],
    );
    addTearDown(container.dispose);
    int selectedTab() =>
        DefaultTabController.of(tester.element(find.byType(TabBar))).index;
    await pumpScreen(tester, container, const AnimeListScreen(year: '2025'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('三'));
    await tester.pump(const Duration(seconds: 1));
    expect(selectedTab(), 3);

    container.read(yearMonthProvider('2025').notifier).selectMonth('04');
    await tester.pump();
    expect(find.byType(TabBar), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(selectedTab(), 3);
    await disposeScreen(tester);
  });

  testWidgets('季番載入失敗時可以重試', (tester) async {
    var isOnline = false;
    final dio =
        Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest:
                  (options, handler) =>
                      isOnline
                          ? handler.resolve(
                            Response(
                              requestOptions: options,
                              statusCode: 200,
                              data: [makeItem(date: '1/5').toJson()],
                            ),
                          )
                          : handler.reject(
                            DioException.connectionTimeout(
                              timeout: const Duration(seconds: 10),
                              requestOptions: options,
                            ),
                          ),
            ),
          );
    final container = ProviderContainer(
      overrides: [
        apiServiceProvider.overrideWithValue(ApiService(dio: dio)),
        animeDatabaseServiceProvider.overrideWithValue(InMemoryAnimeDatabase()),
      ],
    );
    addTearDown(container.dispose);
    await pumpScreen(tester, container, const AnimeListScreen(year: '2025'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('載入失敗'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);

    isOnline = true;
    await tester.tap(find.text('重新載入'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('載入失敗'), findsNothing);
    expect(
      container.read(animeListByYearMonthProvider('2025.01')).value,
      hasLength(1),
    );
    await disposeScreen(tester);
  });

  group('設定頁', () {
    setUp(() {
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
    });

    Future<ProviderContainer> pumpSettings(
      WidgetTester tester,
      InMemoryAnimeDatabase database,
    ) async {
      final preferences = PreferencesService();
      await preferences.init();
      final container = ProviderContainer(
        overrides: [
          preferencesServiceProvider.overrideWithValue(preferences),
          animeDatabaseServiceProvider.overrideWithValue(database),
        ],
      );
      addTearDown(container.dispose);
      await pumpScreen(tester, container, const SettingMainScreen());
      return container;
    }

    testWidgets('可在深色、淺色與跟隨系統之間切換', (tester) async {
      SharedPreferences.setMockInitialValues({'dark_mode': true});
      final container = await pumpSettings(tester, InMemoryAnimeDatabase());
      ThemeMode? shownMode() =>
          tester
              .widget<RadioGroup<ThemeMode>>(find.byType(RadioGroup<ThemeMode>))
              .groupValue;
      expect(shownMode(), ThemeMode.dark);

      for (final (label, mode) in [
        ('跟隨系統', ThemeMode.system),
        ('淺色', ThemeMode.light),
        ('深色', ThemeMode.dark),
      ]) {
        await tester.tap(find.text(label));
        await tester.pump();
        expect(container.read(themeNotifierProvider), mode);
        expect(shownMode(), mode);
      }
      await disposeScreen(tester);
    });

    testWidgets('取消更新後停止轉圈', (tester) async {
      FakePlayStore(startResult: FakePlayStore.declined);
      await pumpSettings(tester, InMemoryAnimeDatabase());

      await tester.tap(find.text('點擊檢查更新'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      await disposeScreen(tester);
    });

    testWidgets('檢查更新失敗時告知使用者', (tester) async {
      FakePlayStore().checkFails = true;
      await pumpSettings(tester, InMemoryAnimeDatabase());

      await tester.tap(find.text('點擊檢查更新'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(toasts, ['檢查更新失敗，請稍後再試']);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await disposeScreen(tester);
    });

    testWidgets('清除收藏資料', (tester) async {
      final database = InMemoryAnimeDatabase([makeItem()]);
      final container = await pumpSettings(tester, database);
      await container.read(favoriteProvider.future);

      await tester.tap(find.text('清除收藏資料'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('確定'));
      await tester.pump(const Duration(seconds: 1));

      expect(database.rows, isEmpty);
      expect(await container.read(favoriteProvider.future), isEmpty);
      expect(toasts, ['清除成功']);
      await disposeScreen(tester);
    });
  });
}
