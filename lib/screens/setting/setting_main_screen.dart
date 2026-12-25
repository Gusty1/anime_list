import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/gestures.dart';
import 'package:anime_list/constants.dart';
import 'package:anime_list/providers/app_update_provider.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/providers/theme_provider.dart';
import 'package:anime_list/services/app_update_service.dart';
import 'package:anime_list/widgets/toast_utils.dart';

/// 設定頁面
///
/// 簡約 Material 3 風格，以 Card 分區塊呈現：外觀、資料、關於。
class SettingMainScreen extends ConsumerStatefulWidget {
  const SettingMainScreen({super.key});

  @override
  ConsumerState<SettingMainScreen> createState() => _SettingMainScreenState();
}

class _SettingMainScreenState extends ConsumerState<SettingMainScreen> {
  PackageInfo? _packageInfo;
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  /// 異步載入 App 版本資訊
  Future<void> _loadPackageInfo() async {
    if (!mounted) return;
    final packageInfo = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        _packageInfo = packageInfo;
      });
    }
  }

  /// 開啟指定網址
  Future<void> _launchUrl(BuildContext context, String url) async {
    if (!mounted) return;
    if (!await launchUrl(Uri.parse(url))) {
      if (context.mounted) {
        ToastUtils.showShortToast(context, '無法開啟連結');
      }
    }
  }

  /// 手動檢查更新，並告知使用者結果
  Future<void> _checkUpdate() async {
    if (_isCheckingUpdate || !mounted) return;

    setState(() => _isCheckingUpdate = true);
    final status = await ref.read(appUpdateServiceProvider).downloadUpdate();
    if (!mounted) return;
    setState(() => _isCheckingUpdate = false);

    switch (status) {
      case AppUpdateStatus.upToDate:
        ToastUtils.showShortToast(context, '已是最新版本 ✓');
      case AppUpdateStatus.failed:
        ToastUtils.showShortToastError(context, '檢查更新失敗，請稍後再試');
      case AppUpdateStatus.downloaded || AppUpdateStatus.canceled:
        break;
    }
  }

  /// 顯示清除資料確認對話框
  void _showClearDataDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('確定清除'),
          content: const Text('所有收藏的動漫都會被清除，確定繼續?'),
          actions: <Widget>[
            TextButton(
              child: const Text('取消'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () async {
                await ref.read(favoriteProvider.notifier).clear();
                if (dialogContext.mounted) {
                  ToastUtils.showShortToast(dialogContext, '清除成功');
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('確定'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      children: [
        // ── 外觀 ──
        _SectionLabel(label: '外觀', textTheme: textTheme, colorScheme: colorScheme),
        const SizedBox(height: 6),
        Card(
          margin: EdgeInsets.zero,
          child: RadioGroup<ThemeMode>(
            groupValue: ref.watch(themeNotifierProvider),
            onChanged: (mode) {
              if (mode == null) return;
              ref.read(themeNotifierProvider.notifier).setThemeMode(mode);
            },
            child: Column(
              children: [
                for (final (mode, label, icon) in const [
                  (ThemeMode.system, '跟隨系統', Icons.brightness_auto_outlined),
                  (ThemeMode.light, '淺色', Icons.wb_sunny_outlined),
                  (ThemeMode.dark, '深色', Icons.nightlight_round),
                ])
                  RadioListTile<ThemeMode>(
                    value: mode,
                    title: Text(label),
                    secondary: Icon(icon, color: colorScheme.primary),
                    controlAffinity: ListTileControlAffinity.trailing,
                    // 淺色模式的 primary 對比度不足 3，選取狀態會看不清楚
                    activeColor: colorScheme.onSurface,
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ── 資料 ──
        _SectionLabel(label: '資料', textTheme: textTheme, colorScheme: colorScheme),
        const SizedBox(height: 6),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(Icons.delete_outline, color: colorScheme.error),
            title: const Text('清除收藏資料'),
            subtitle: const Text('刪除所有已收藏的動漫'),
            trailing: Icon(
              Icons.chevron_right,
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () => _showClearDataDialog(context),
          ),
        ),

        const SizedBox(height: 20),

        // ── 關於 ──
        _SectionLabel(label: '關於', textTheme: textTheme, colorScheme: colorScheme),
        const SizedBox(height: 6),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              // 版本與更新
              ListTile(
                leading: Icon(Icons.info_outline, color: colorScheme.primary),
                title: Text('版本 ${_packageInfo?.version ?? loadingMessage}'),
                subtitle: const Text('點擊檢查更新'),
                trailing: _isCheckingUpdate
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : Icon(
                        Icons.system_update_outlined,
                        color: colorScheme.onSurfaceVariant,
                      ),
                onTap: _isCheckingUpdate ? null : _checkUpdate,
              ),

              Divider(height: 1, indent: 16, endIndent: 16, color: colorScheme.outlineVariant),

              // 致謝
              ListTile(
                leading: Icon(Icons.favorite_outline, color: colorScheme.primary),
                title: const Text('致謝'),
                subtitle: RichText(
                  text: TextSpan(
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    children: <TextSpan>[
                      const TextSpan(text: '動漫資料來源：'),
                      TextSpan(
                        text: 'ACG Taiwan Anime List',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          decoration: TextDecoration.underline,
                          decorationColor: colorScheme.primary,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _launchUrl(context, originUrl),
                      ),
                      const TextSpan(text: '\nPV 來源：'),
                      TextSpan(
                        text: 'MyAnimeList',
                        style: TextStyle(
                          color: colorScheme.onSurface,
                          decoration: TextDecoration.underline,
                          decorationColor: colorScheme.primary,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => _launchUrl(context, malUrl),
                      ),
                    ],
                  ),
                ),
                isThreeLine: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
      ],
    );
  }
}

/// 區塊標題 Label
class _SectionLabel extends StatelessWidget {
  final String label;
  final TextTheme textTheme;
  final ColorScheme colorScheme;

  const _SectionLabel({
    required this.label,
    required this.textTheme,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: textTheme.labelLarge?.copyWith(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
