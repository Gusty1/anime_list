import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/api_provider.dart';
import 'package:anime_list/utils/logger.dart';

/// 以季番（`YYYY.MM`）從 API 載入動漫列表
///
/// 使用 [AsyncValue] 自動管理 loading / data / error 三種狀態。
///
/// 停用 Riverpod 的自動重試：由錯誤畫面的「重新載入」按鈕決定何時再試。
final animeListByYearMonthProvider = FutureProvider.autoDispose.family<
  List<AnimeItem>,
  String
>((ref, yearMonth) async {
  try {
    final animeList = await ref
        .read(apiServiceProvider)
        .fetchAnimeInfoByYearMonth(yearMonth);
    appLogger.d(
      'animeListByYearMonthProvider: 取得 ${animeList.length} 筆資料 ($yearMonth)',
    );
    return animeList;
  } catch (e, stack) {
    appLogger.e(
      'animeListByYearMonthProvider: 載入失敗 ($yearMonth)',
      error: e,
      stackTrace: stack,
    );
    rethrow;
  }
}, retry: (_, _) => null);
