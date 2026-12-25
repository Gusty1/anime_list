import 'package:material_ui/material_ui.dart';
import 'package:anime_list/main.dart' show navigatorKey;
import 'package:anime_list/utils/logger.dart';
import 'package:anime_list/widgets/toast_utils.dart';

/// 顯示「更新已下載，立即重啟安裝」的提示
///
/// 下載可能在任何頁面完成，因此透過 [navigatorKey] 顯示。
void showInstallUpdateDialog(Future<void> Function() install) {
  final context = navigatorKey.currentContext;
  if (context == null) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('更新已下載完成'),
          content: const Text('重啟 App 即可完成安裝，現在重啟嗎？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('稍後'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                try {
                  await install();
                } catch (e, stack) {
                  appLogger.e('安裝更新失敗', error: e, stackTrace: stack);
                  if (!context.mounted) return;
                  ToastUtils.showShortToastError(context, '更新安裝失敗，請稍後再試');
                }
              },
              child: const Text('立即重啟'),
            ),
          ],
        ),
  );
}
