import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/widgets/app_loading_indicator.dart';
import 'package:anime_list/screens/anime/anime_detail_screen.dart';
import 'package:anime_list/widgets/favorite/toggle_favorite.dart';

/// 封面圖寬度
const double _coverWidth = 130.0;

/// 封面圖高度
const double _coverHeight = 180.0;

/// 動畫卡片元件
///
/// 顯示單一動畫項目的資訊（封面圖、名稱、播出時間等），
/// 點擊後開啟詳細資訊彈窗。
class AnimeCard extends ConsumerStatefulWidget {
  final AnimeItem animeItem;

  /// 是否為收藏頁視圖。
  ///
  /// `true` 時顯示含年份的完整首播日，不加「首播時間」前綴；
  /// `false`（預設）時頁面已標明年份，只顯示月日並加上前綴。
  final bool isFavoriteView;

  const AnimeCard({
    super.key,
    required this.animeItem,
    this.isFavoriteView = false,
  });

  @override
  ConsumerState<AnimeCard> createState() => _AnimeCardState();
}

class _AnimeCardState extends ConsumerState<AnimeCard> {
  /// 組合日期顯示文字
  ///
  /// 列表頁（[isFavoriteView] == false）加「首播時間」前綴；
  /// 收藏頁（[isFavoriteView] == true）直接顯示完整日期，語境已明確。
  String get _dateDisplayText {
    final item = widget.animeItem;
    return widget.isFavoriteView
        ? '${item.date} ${item.time}'
        : '首播時間: ${item.monthDay} ${item.time}';
  }

  @override
  Widget build(BuildContext context) {
    // 從 Provider 讀取收藏狀態，避免個別 DB 查詢
    final isFavorite = ref.watch(
      favoriteKeysProvider.select((keys) => keys.contains(widget.animeItem.key)),
    );
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: colorScheme.surfaceContainerLow,
      elevation: 1.0,
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (!mounted) return;
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AnimeDetailScreen(
                animeItem: widget.animeItem,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 左側封面圖（含收藏愛心 overlay）──
              SizedBox(
                width: _coverWidth,
                height: _coverHeight,
                child: Stack(
                  children: [
                    // 封面圖
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10.0),
                        child: CachedNetworkImage(
                          imageUrl: widget.animeItem.fullImageUrl,
                          fit: BoxFit.cover,
                          // 依顯示高度解碼，避免原圖佔滿圖片快取；只指定一邊才不會變形
                          memCacheHeight:
                              (_coverHeight *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          placeholder:
                              (context, url) => const AppLoadingIndicator(),
                          errorWidget:
                              (context, url, error) => Container(
                                color: colorScheme.surfaceContainerHighest,
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: colorScheme.onSurfaceVariant,
                                  size: 36.0,
                                ),
                              ),
                        ),
                      ),
                    ),

                    // 收藏愛心按鈕（右上角 overlay）
                    Positioned(
                      top: 0,
                      right: 0,
                      child: _FavoriteOverlayButton(
                        isFavorite: isFavorite,
                        onTap: () => toggleFavorite(context, ref, widget.animeItem),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12.0),

              // ── 右側文字資訊 ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 動畫名稱
                    Text(
                      widget.animeItem.name,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2.0),

                    // 原作名
                    Text(
                      widget.animeItem.originalName,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6.0),

                    // 播出資訊
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            _dateDisplayText,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2.0),
                    Row(
                      children: [
                        Icon(
                          Icons.tv,
                          size: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${widget.animeItem.displayCarrier} / ${widget.animeItem.season}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6.0),

                    // 簡介
                    Text(
                      widget.animeItem.description,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 封面圖右上角收藏愛心按鈕
///
/// 封裝半透明圓形背景與愛心圖示，將愛心 overlay 邏輯從 [AnimeCard]
/// 的巢狀結構中獨立出來，降低 [AnimeCard.build] 的巢狀深度。
class _FavoriteOverlayButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onTap;

  const _FavoriteOverlayButton({
    required this.isFavorite,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: isFavorite ? '取消收藏' : '收藏動漫',
      onPressed: onTap,
      // 圖示維持在封面右上角，可點範圍則為建議的 48dp
      constraints: const BoxConstraints.tightFor(
        width: kMinInteractiveDimension,
        height: kMinInteractiveDimension,
      ),
      alignment: Alignment.topRight,
      padding: EdgeInsets.zero,
      icon: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colorScheme.surface.withValues(alpha: 0.75),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isFavorite ? Icons.favorite : Icons.favorite_border,
          color: isFavorite ? colorScheme.error : colorScheme.onSurfaceVariant,
          size: 20,
        ),
      ),
    );
  }
}
