import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/anime_list_provider.dart';
import 'package:anime_list/providers/year_month_provider.dart';
import 'package:anime_list/widgets/app_loading_indicator.dart';
import 'package:anime_list/utils/date_helper.dart';
import 'package:anime_list/widgets/anime/anime_list.dart';
import 'package:anime_list/widgets/load_error_view.dart';

/// 動畫清單頁面
///
/// 根據使用者選擇的年份載入動畫資料，
/// 透過星期 Tab 切換顯示不同天的動畫列表。
/// 最後一個 Tab「其他」顯示 date 為空或無法解析的項目（OVA、特別篇等）。
class AnimeListScreen extends ConsumerStatefulWidget {
  final String year;

  const AnimeListScreen({super.key, required this.year});

  @override
  ConsumerState<AnimeListScreen> createState() => _AnimeListScreenState();
}

class _AnimeListScreenState extends ConsumerState<AnimeListScreen> {
  /// Tab 索引 (0=日, 1=一...) 到 DateTime.weekday 的映射（共 7 個星期 Tab）
  static const List<int> _indexToWeekday = [
    DateTime.sunday,
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
  ];

  /// 7 個星期 Tab + 1 個「其他」Tab 的過濾結果快取，只在 animeList 改變時重新計算
  List<List<AnimeItem>>? _cachedFilteredLists;
  List<AnimeItem>? _lastAnimeList;

  /// 根據最新的 [animeList] 計算並快取所有 Tab 的過濾結果
  ///
  /// 前 7 個索引對應星期日~六，最後一個索引為「其他」（date 空或無法解析）。
  /// 只在 [animeList] 參考改變時重新計算，避免每次 build 重複過濾排序。
  void _rebuildCache(List<AnimeItem> animeList) {
    _lastAnimeList = animeList;

    // 星期 Tab（0~6）
    final weekdayLists = List.generate(_indexToWeekday.length, (index) {
      return DateHelper.filterByWeekday(animeList, _indexToWeekday[index]);
    });

    // 「其他」Tab：date 為空或無法解析的項目
    final otherList = DateHelper.filterOther(animeList);

    _cachedFilteredLists = [...weekdayLists, otherList];
  }

  @override
  Widget build(BuildContext context) {
    final yearMonth = ref.watch(yearMonthProvider(widget.year));
    final animeListAsyncValue = ref.watch(
      animeListByYearMonthProvider(yearMonth),
    );

    const List<Widget> tabs = [
      Text('日'),
      Text('一'),
      Text('二'),
      Text('三'),
      Text('四'),
      Text('五'),
      Text('六'),
      Text('其他'),
    ];

    // 只有在 animeList 參考改變時才重新計算快取，保持 build() 的純函式特性
    final latestList = animeListAsyncValue.value;
    if (latestList != null && !identical(_lastAnimeList, latestList)) {
      _rebuildCache(latestList);
    }
    final filteredLists = _cachedFilteredLists;

    // 「其他」Tab 有資料才顯示，否則隱藏（只顯示星期 Tab）
    final hasOther = filteredLists?.last.isNotEmpty ?? false;
    final visibleTabs = hasOther ? tabs : tabs.sublist(0, 7);

    final content = animeListAsyncValue.when(
      // 按下「重新載入」後顯示載入動畫，讓使用者知道正在重試
      skipLoadingOnRefresh: false,
      loading: () => const Center(child: AppLoadingIndicator()),
      data: (animeList) {
        if (animeList.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 64.0,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12.0),
                Text(
                  '尚未公布',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        }

        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return Column(
          children: [
            Container(
              height: kToolbarHeight,
              color: colorScheme.inversePrimary,
              child: TabBar(
                tabs: visibleTabs,
                labelPadding: EdgeInsets.zero,
                indicatorColor: colorScheme.onSurface,
                labelColor: colorScheme.onSurface,
                labelStyle: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                unselectedLabelColor: colorScheme.onSurfaceVariant,
                unselectedLabelStyle: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final list in filteredLists!.take(visibleTabs.length))
                    AnimeList(animeList: list),
                ],
              ),
            ),
          ],
        );
      },
      error:
          (err, stack) => LoadErrorView(
            message: '請確認網路連線後再試一次',
            onRetry:
                () => ref.invalidate(animeListByYearMonthProvider(yearMonth)),
          ),
    );

    // 放在載入狀態之外，換季重新載入時才會停在原本選的星期
    return DefaultTabController(length: visibleTabs.length, child: content);
  }
}
