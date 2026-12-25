import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/anime_database_provider.dart';
import 'package:anime_list/utils/date_helper.dart';
import 'package:anime_list/utils/logger.dart';

/// 收藏的唯一入口：切換、清空與排序規則都集中在這裡
///
/// 狀態永遠是「全部」收藏（由新到舊），畫面上的搜尋請用 [searchFavorites] 過濾，
/// 不可取代此狀態，否則其他畫面會誤判作品未收藏。
class FavoriteNotifier extends AsyncNotifier<List<AnimeItem>> {
  @override
  Future<List<AnimeItem>> build() => _fetchAll();

  /// 取得所有收藏（由新到舊排序）
  Future<List<AnimeItem>> _fetchAll() async {
    final result =
        await ref.read(animeDatabaseServiceProvider).getAllAnimeItems();

    appLogger.d('FavoriteNotifier: 取得 ${result.length} 筆收藏');
    return result..sort(
      (a, b) => DateHelper.compareAnimeByDateTime(a, b, descending: true),
    );
  }

  /// 切換收藏狀態，回傳切換後是否為已收藏
  ///
  /// 以畫面目前顯示的狀態為準，確保結果符合使用者看到的愛心。
  Future<bool> toggle(AnimeItem item) async {
    final isFavorite =
        state.value?.any((favorite) => favorite.key == item.key) ?? false;
    final database = ref.read(animeDatabaseServiceProvider);

    if (isFavorite) {
      await database.deleteAnimeItem(item);
    } else {
      await database.insertAnimeItem(item);
    }

    ref.invalidateSelf();
    return !isFavorite;
  }

  /// 清空所有收藏
  Future<void> clear() async {
    await ref.read(animeDatabaseServiceProvider).clearAllAnimeItems();
    ref.invalidateSelf();
  }

  /// 重新載入收藏列表
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_fetchAll);
  }
}

/// 收藏動漫列表的 Provider
final favoriteProvider =
    AsyncNotifierProvider<FavoriteNotifier, List<AnimeItem>>(
      () => FavoriteNotifier(),
      // 由畫面上的「重新載入」負責重試，不讓使用者在自動重試期間一直等待
      retry: (_, _) => null,
    );

/// 已收藏作品的識別快取
///
/// 供 [AnimeCard] 直接查詢收藏狀態，避免每張卡片各自發出獨立 DB 查詢（N+1 問題）。
/// 當 [favoriteProvider] 更新時，此 Provider 會自動失效並重新計算。
final favoriteKeysProvider = Provider<Set<AnimeKey>>((ref) {
  final favorites = ref.watch(favoriteProvider).value ?? const [];
  return {for (final item in favorites) item.key};
});

/// 依名稱過濾收藏（不分大小寫），空白關鍵字回傳全部
List<AnimeItem> searchFavorites(List<AnimeItem> favorites, String query) {
  final keyword = query.trim().toLowerCase();
  return favorites
      .where((item) => item.name.toLowerCase().contains(keyword))
      .toList();
}
