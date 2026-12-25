import 'package:material_ui/material_ui.dart';

/// 載入失敗畫面，提供按鈕讓使用者主動重試
class LoadErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  /// 給使用者的補充說明，例如檢查網路
  final String? message;

  const LoadErrorView({super.key, required this.onRetry, this.message});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
            size: 60,
          ),
          const SizedBox(height: 12),
          Text('載入失敗', style: textTheme.titleLarge),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(
              message!,
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('重新載入'),
          ),
        ],
      ),
    );
  }
}
