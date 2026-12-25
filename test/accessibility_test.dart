import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anime_list/main.dart' show darkTheme, lightTheme;
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/models/hitokoto.dart';
import 'package:anime_list/providers/anime_database_provider.dart';
import 'package:anime_list/providers/anime_list_provider.dart';
import 'package:anime_list/providers/hitokoto_provider.dart';
import 'package:anime_list/providers/year_month_provider.dart';
import 'package:anime_list/screens/anime/anime_detail_screen.dart';
import 'package:anime_list/screens/anime/anime_list_screen.dart';
import 'package:anime_list/screens/anime/anime_main_screen.dart';
import 'package:anime_list/screens/favorite/favorite_main_screen.dart';
import 'package:anime_list/screens/setting/setting_main_screen.dart';
import 'package:anime_list/services/preferences_service.dart';
import 'package:anime_list/widgets/anime/anime_bottom_bar.dart';
import 'package:anime_list/widgets/anime/anime_card.dart';
import 'package:anime_list/widgets/load_error_view.dart';
import 'package:anime_list/widgets/my_drawer.dart';

import 'helpers/test_helpers.dart';

/// 每個畫面在淺色與深色模式下的文字對比度、可點範圍與報讀名稱
void main() {
  final item = makeItem(official: 'https://example.com');

  const quote = Hitokoto(
    id: 1,
    uuid: '',
    hitokoto: '名言',
    type: 'a',
    from: '作品名稱',
    fromWho: null,
    creator: '',
    creatorUid: 1,
    reviewer: 1,
    commitFrom: '',
    createdAt: '',
    length: 2,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockMethodChannel('plugins.flutter.io/path_provider', (_) async => '.');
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

  Future<ProviderContainer> createContainer({
    List<AnimeItem> favorites = const [],
  }) async {
    final preferences = PreferencesService();
    await preferences.init();
    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(preferences),
        animeDatabaseServiceProvider.overrideWithValue(
          InMemoryAnimeDatabase(favorites),
        ),
        animeListByYearMonthProvider.overrideWith((_, _) async => [item]),
        hitokotoProvider.overrideWith((_) async => quote),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  final screens = <String, Widget>{
    '首頁': const AnimeMainScreen(),
    '側選單': const MyDrawer(),
    '季番清單': const AnimeListScreen(year: '2025'),
    '季番切換列': const AnimeBottomBar(year: '2025'),
    '空的收藏頁': const FavoriteMainScreen(),
    '主要按鈕': FilledButton(onPressed: () {}, child: const Text('立即重啟')),
    '設定頁': const SettingMainScreen(),
    '詳細頁': AnimeDetailScreen(animeItem: item),
    '載入失敗': LoadErrorView(message: '請確認網路連線後再試一次', onRetry: () {}),
  };

  for (final (mode, theme) in [('淺色', lightTheme), ('深色', darkTheme)]) {
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name的文字在$mode模式看得清楚', (tester) async {
        await pumpScreen(tester, await createContainer(), screen, theme: theme);

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await disposeScreen(tester);
      });
    }

    testWidgets('收藏清單的文字在$mode模式看得清楚', (tester) async {
      await pumpScreen(
        tester,
        await createContainer(favorites: [item]),
        const FavoriteMainScreen(),
        theme: theme,
      );

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await disposeScreen(tester);
    });

    testWidgets('對話框按鈕在$mode模式看得清楚', (tester) async {
      await pumpScreen(
        tester,
        await createContainer(),
        const SettingMainScreen(),
        theme: theme,
      );
      await tester.tap(find.text('清除收藏資料'));
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await disposeScreen(tester);
    });
  }

  for (final (mode, theme) in [('淺色', lightTheme), ('深色', darkTheme)]) {
    // textContrastGuideline 不會檢查 Tab 文字，因此直接計算
    testWidgets('選中的星期在$mode模式看得清楚', (tester) async {
      await pumpScreen(
        tester,
        await createContainer(),
        const AnimeListScreen(year: '2025'),
        theme: theme,
      );

      final tabBar = tester.widget<TabBar>(find.byType(TabBar));
      final background = theme.colorScheme.inversePrimary.computeLuminance();
      for (final color in [
        tabBar.labelColor!,
        tabBar.unselectedLabelColor!,
        tabBar.indicatorColor!,
      ]) {
        final luminances = [color.computeLuminance(), background]..sort();
        expect(
          (luminances.last + 0.05) / (luminances.first + 0.05),
          greaterThanOrEqualTo(4.5),
        );
      }
      await disposeScreen(tester);
    });
  }

  testWidgets('卡片的可點範圍足夠，愛心有報讀名稱', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(
      tester,
      await createContainer(),
      AnimeCard(animeItem: item),
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await disposeScreen(tester);
  });

  testWidgets('今年的季番切換列預設停在當季', (tester) async {
    final now = DateTime.now();
    final container = await createContainer();
    await pumpScreen(tester, container, AnimeBottomBar(year: '${now.year}'));

    int selected() =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    expect(selected(), (now.month - 1) ~/ 3);

    await tester.tap(find.text('春番'));
    await tester.pump();
    expect(selected(), 1);
    expect(container.read(yearMonthProvider('${now.year}')), '${now.year}.04');
    await disposeScreen(tester);
  });
}
