import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anime_list/providers/theme_provider.dart';
import 'package:anime_list/services/preferences_service.dart';

void main() {
  Future<ProviderContainer> containerWithSaved(
    Map<String, Object> saved,
  ) async {
    SharedPreferences.setMockInitialValues(saved);
    final preferences = PreferencesService();
    await preferences.init();
    final container = ProviderContainer(
      overrides: [preferencesServiceProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('沒有選過時跟隨系統，也不寫入偏好', () async {
    final container = await containerWithSaved({});

    expect(container.read(themeNotifierProvider), ThemeMode.system);
    expect(container.read(preferencesServiceProvider).getIsDarkMode(), isNull);
  });

  for (final saved in <Map<String, Object>>[
    {},
    {'dark_mode': true},
    {'dark_mode': false},
  ]) {
    for (final mode in ThemeMode.values) {
      test('原本偏好為 $saved 時選擇 ${mode.name}，重新啟動後仍保留', () async {
        final container = await containerWithSaved(saved);

        await container.read(themeNotifierProvider.notifier).setThemeMode(mode);

        expect(container.read(themeNotifierProvider), mode);
        container.invalidate(themeNotifierProvider);
        expect(container.read(themeNotifierProvider), mode);
      });
    }
  }

  test('沿用舊版已儲存的偏好', () async {
    final container = await containerWithSaved({'dark_mode': false});

    expect(container.read(themeNotifierProvider), ThemeMode.light);
  });
}
