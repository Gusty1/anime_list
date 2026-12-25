import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/widgets/anime/anime_list.dart';
import 'package:anime_list/widgets/app_loading_indicator.dart';
import 'package:anime_list/widgets/load_error_view.dart';

/// 收藏頁面
///
/// 使用 [favoriteProvider] (AsyncNotifierProvider) 管理收藏列表狀態，
/// 支援搜尋、重新載入功能。
class FavoriteMainScreen extends ConsumerStatefulWidget {
  const FavoriteMainScreen({super.key});

  @override
  ConsumerState<FavoriteMainScreen> createState() => _FavoriteMainScreenState();
}

class _FavoriteMainScreenState extends ConsumerState<FavoriteMainScreen> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  /// 清空搜尋欄，恢復顯示全部收藏
  void _clearSearch() => setState(_textController.clear);

  /// 搜尋欄 UI，輸入時即時過濾
  ///
  /// [hasNoFavorites] 為 true 時表示收藏列表完全為空（非搜尋無結果），
  /// 此時沒有東西可搜尋，停用輸入框。
  Widget _buildSearchBar({required bool hasNoFavorites}) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: TextField(
          enabled: !hasNoFavorites,
          controller: _textController,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: '搜尋收藏的動漫...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon:
                _textController.text.isEmpty
                    ? null
                    : IconButton(
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.clear),
                      tooltip: '清除搜尋',
                    ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            filled: false,
          ),
          keyboardType: TextInputType.text,
        ),
      ),
    );
  }

  /// 空收藏列表的提示狀態 UI
  Widget _buildEmptyState(
    BuildContext context, {
    required bool hasNoFavorites,
  }) {
    final emptyText = hasNoFavorites ? '尚未收藏任何動漫' : '找不到符合條件的動漫';
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_border,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            size: 60,
          ),
          Center(
            child: Text(
              emptyText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 有資料時的收藏列表 UI（含計數器與下拉重新整理）
  Widget _buildFavoriteList(
    BuildContext context,
    List<AnimeItem> animeList,
  ) {
    return Expanded(
      child: Column(
        children: [
          Center(
            child: Text.rich(
              TextSpan(
                text: '共收藏 ',
                children: <TextSpan>[
                  TextSpan(
                    text: '${animeList.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const TextSpan(text: ' 部動漫'),
                ],
              ),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _clearSearch();
                await ref.read(favoriteProvider.notifier).refresh();
              },
              child: AnimeList(
                animeList: animeList,
                isFavoriteView: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favoriteAsync = ref.watch(favoriteProvider);

    final hasNoFavorites = favoriteAsync.value?.isEmpty ?? false;

    return Container(
      padding: const EdgeInsets.all(5.0),
      margin: const EdgeInsets.all(5.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildSearchBar(hasNoFavorites: hasNoFavorites),

          // 收藏列表（使用 AsyncValue.when 處理狀態）
          favoriteAsync.when(
            loading: () => const Expanded(child: AppLoadingIndicator()),
            error:
                (err, stack) => Expanded(
                  child: LoadErrorView(
                    onRetry: () => ref.invalidate(favoriteProvider),
                  ),
                ),
            data: (favorites) {
              final animeList = searchFavorites(
                favorites,
                _textController.text,
              );
              if (animeList.isEmpty) {
                return _buildEmptyState(
                  context,
                  hasNoFavorites: hasNoFavorites,
                );
              }
              return _buildFavoriteList(context, animeList);
            },
          ),
        ],
      ),
    );
  }
}
