import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/utils/logger.dart';
import 'package:anime_list/widgets/toast_utils.dart';

/// 切換收藏並以 Toast 告知結果，供卡片與詳細頁的愛心按鈕共用
Future<void> toggleFavorite(
  BuildContext context,
  WidgetRef ref,
  AnimeItem item,
) async {
  try {
    final isFavorite = await ref.read(favoriteProvider.notifier).toggle(item);
    if (!context.mounted) return;
    ToastUtils.showShortToast(context, isFavorite ? '收藏成功' : '取消收藏成功');
  } catch (e, stack) {
    appLogger.e('切換收藏失敗: ${item.name}', error: e, stackTrace: stack);
    if (!context.mounted) return;
    ToastUtils.showShortToastError(context, '發生錯誤');
  }
}
