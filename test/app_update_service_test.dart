import 'package:flutter_test/flutter_test.dart';
import 'package:anime_list/services/app_update_service.dart';

import 'helpers/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int promptCount;
  late AppUpdateService service;

  setUp(() {
    promptCount = 0;
    service = AppUpdateService(onDownloaded: (_) => promptCount++);
  });

  test('沒有新版本', () async {
    FakePlayStore(updateAvailability: FakePlayStore.notAvailable);

    expect(await service.downloadUpdate(), AppUpdateStatus.upToDate);
    expect(promptCount, 0);
  });

  test('使用者在 Play 視窗取消時立即結束', () async {
    FakePlayStore(startResult: FakePlayStore.declined);

    final status = await service.downloadUpdate().timeout(
      const Duration(seconds: 1),
    );

    expect(status, AppUpdateStatus.canceled);
    expect(promptCount, 0);
  });

  test('下載完成後提示安裝', () async {
    final store = FakePlayStore();

    final result = service.downloadUpdate();
    await pumpEventQueue();
    store.emitInstallStatus(FakePlayStore.statusDownloaded);

    expect(await result, AppUpdateStatus.downloaded);
    expect(promptCount, 1);
  });

  for (final (label, code, expected) in [
    ('下載失敗', FakePlayStore.statusFailed, AppUpdateStatus.failed),
    ('從通知列取消下載', FakePlayStore.statusCanceled, AppUpdateStatus.canceled),
  ]) {
    test('$label後流程結束，可以再次檢查', () async {
      final store = FakePlayStore();

      final result = service.downloadUpdate();
      await pumpEventQueue();
      store
        ..emitInstallStatus(FakePlayStore.statusDownloading)
        ..emitInstallStatus(code);

      expect(await result.timeout(const Duration(seconds: 1)), expected);
      expect(promptCount, 0);

      final retry = service.downloadUpdate();
      await pumpEventQueue();
      store.emitInstallStatus(FakePlayStore.statusDownloaded);
      expect(
        await retry.timeout(const Duration(seconds: 1)),
        AppUpdateStatus.downloaded,
      );
    });
  }

  test('App 重開時上次的下載還在進行，會接續等到下載完成', () async {
    final store = FakePlayStore(
      updateAvailability: FakePlayStore.inProgress,
      installStatus: FakePlayStore.statusDownloading,
    );

    final result = service.downloadUpdate();
    await pumpEventQueue();
    store.emitInstallStatus(FakePlayStore.statusDownloaded);

    expect(
      await result.timeout(const Duration(seconds: 1)),
      AppUpdateStatus.downloaded,
    );
    expect(promptCount, 1);
  });

  test('上次已下載但尚未安裝，直接提示安裝而不重新下載', () async {
    final store = FakePlayStore(installStatus: FakePlayStore.statusDownloaded);

    expect(await service.downloadUpdate(), AppUpdateStatus.downloaded);
    expect(promptCount, 1);
    expect(store.calls, isNot(contains('startFlexibleUpdateAndroid')));
  });

  test('自動與手動檢查同時進行時，只提示一次', () async {
    final store = FakePlayStore();

    final automatic = service.downloadUpdate();
    final manual = service.downloadUpdate();
    await pumpEventQueue();
    store.emitInstallStatus(FakePlayStore.statusDownloaded);

    expect(await automatic, AppUpdateStatus.downloaded);
    expect(await manual, AppUpdateStatus.downloaded);
    expect(promptCount, 1);
  });

  test('無法連線到 Google Play 時回報失敗，之後可以重試', () async {
    final store = FakePlayStore(updateAvailability: FakePlayStore.notAvailable)
      ..checkFails = true;
    expect(await service.downloadUpdate(), AppUpdateStatus.failed);

    store.checkFails = false;
    expect(await service.downloadUpdate(), AppUpdateStatus.upToDate);
  });
}
