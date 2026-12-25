import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 各層不可匯入的資料夾；依賴方向是 models ← services ← providers ← 畫面
const _forbiddenImports = {
  'models': ['services', 'providers', 'screens', 'widgets'],
  'utils': ['services', 'providers', 'screens', 'widgets'],
  'services': ['providers', 'screens', 'widgets'],
  'providers': ['screens', 'widgets'],
};

/// 負責把畫面接上路由與更新流程，必須認得畫面
const _wiringFiles = {
  'lib/providers/router_provider.dart',
  'lib/providers/app_update_provider.dart',
};

/// 列出 [folder] 下符合 [pattern] 的「檔案:行號」
List<String> _matches(String folder, RegExp pattern) => [
  for (final file in Directory(folder).listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      for (final (index, line) in file.readAsLinesSync().indexed)
        if (pattern.hasMatch(line))
          '${file.path.replaceAll(r'\', '/')}:${index + 1}',
];

void main() {
  for (final MapEntry(key: layer, value: forbidden)
      in _forbiddenImports.entries) {
    test('$layer 不依賴 ${forbidden.join('、')}', () {
      final violations = _matches(
        'lib/$layer',
        RegExp("import 'package:anime_list/(${forbidden.join('|')})/"),
      ).where((match) => !_wiringFiles.any(match.startsWith));

      expect(violations, isEmpty);
    });
  }

  test('顏色一律取自主題，不寫死 Colors.*', () {
    expect(_matches('lib', RegExp(r'\bColors\.(?!transparent\b)')), isEmpty);
  });
}
