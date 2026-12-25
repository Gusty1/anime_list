import 'package:feedback/feedback.dart';
// feedback 套件仍使用舊版 Material
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show ThemeMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
// 只在測試中替換郵件套件的平台實作
// ignore: depend_on_referenced_packages
import 'package:flutter_email_sender_platform_interface/flutter_email_sender_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anime_list/l10n/zh_tw_feedback_localizations.dart';
import 'package:anime_list/main.dart' show feedbackDarkTheme;
import 'package:anime_list/widgets/my_scaffold_wrapper.dart';

import 'helpers/test_helpers.dart';

class FakeEmailApp extends FlutterEmailSenderPlatform {
  FakeEmailApp({this.isInstalled = true});

  final bool isInstalled;
  final sent = <Email>[];

  @override
  Future<EmailCapabilities> getCapabilities() async =>
      const EmailCapabilities.none();

  @override
  Future<void> send(Email email) async {
    if (!isInstalled) throw PlatformException(code: 'not_available');
    sent.add(email);
  }
}

/// 從意見回饋按鈕到開啟郵件 App 的流程
void main() {
  late List<String> toasts;

  setUp(() {
    toasts = mockToast();
    mockMethodChannel('plugins.flutter.io/path_provider', (_) async => '.');
  });

  Future<void> writeFeedback(
    WidgetTester tester, {
    legacy.ThemeMode themeMode = legacy.ThemeMode.light,
  }) async {
    await tester.pumpWidget(
      BetterFeedback(
        localizationsDelegates: const [ZhTwFeedbackLocalizations.delegate],
        darkTheme: feedbackDarkTheme,
        themeMode: themeMode,
        child: const MaterialApp(
          home: MyScaffoldWrapper(title: '首頁', body: SizedBox()),
        ),
      ),
    );
    await tester.tap(find.byTooltip('意見回饋'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('text_input_field')), '很好用');
    await tester.pumpAndSettle();
  }

  Future<void> submitFeedback(WidgetTester tester) async {
    await writeFeedback(tester);
    // 截圖與寫檔需要真實的非同步環境
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('submit_feedback_button')));
      for (var i = 0; i < 200 && toasts.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    // 等回饋面板關閉的動畫結束
    await tester.pumpAndSettle();
  }

  testWidgets('送出回饋會帶入內容與截圖，並告知已開啟郵件 App', (tester) async {
    final emailApp = FakeEmailApp();
    FlutterEmailSenderPlatform.instance = emailApp;

    await submitFeedback(tester);

    expect(emailApp.sent.single.body, '很好用');
    expect(emailApp.sent.single.attachmentPaths, hasLength(1));
    expect(toasts, ['已開啟郵件 App']);
  });

  testWidgets('深色模式下看得到正在輸入的文字', (tester) async {
    await writeFeedback(tester, themeMode: legacy.ThemeMode.dark);

    final text = tester.widget<EditableText>(find.byType(EditableText)).style;
    final textLuminance = text.color!.computeLuminance();
    final sheetLuminance =
        feedbackDarkTheme.feedbackSheetColor.computeLuminance();
    expect((textLuminance + 0.05) / (sheetLuminance + 0.05), greaterThan(4.5));
  });

  testWidgets('沒有郵件 App 時告知寄送失敗', (tester) async {
    FlutterEmailSenderPlatform.instance = FakeEmailApp(isInstalled: false);

    await submitFeedback(tester);

    expect(toasts, ['寄送回饋郵件失敗']);
  });
}
