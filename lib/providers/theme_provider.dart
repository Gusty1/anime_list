import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/services/preferences_service.dart';
import 'package:anime_list/utils/logger.dart';

/// 管理深淺色模式
///
/// 預設跟隨系統；使用者選擇淺色或深色後才固定並存入偏好。
class ThemeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final isDarkMode = ref.read(preferencesServiceProvider).getIsDarkMode();
    if (isDarkMode == null) return ThemeMode.system;
    return isDarkMode ? ThemeMode.dark : ThemeMode.light;
  }

  /// 套用使用者選擇的模式並儲存偏好
  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(preferencesServiceProvider).setDarkMode(switch (mode) {
      ThemeMode.system => null,
      ThemeMode.light => false,
      ThemeMode.dark => true,
    });
    appLogger.d('深淺色模式已更新為: ${mode.name}');
  }
}

/// 深淺色模式的 NotifierProvider
final themeNotifierProvider = NotifierProvider<ThemeNotifier, ThemeMode>(
  () => ThemeNotifier(),
);
