import 'dart:async';

import 'package:in_app_update_flutter/in_app_update_flutter.dart';
import 'package:anime_list/utils/logger.dart';

/// 一次更新流程的結果
enum AppUpdateStatus { upToDate, downloaded, canceled, failed }

/// Google Play 應用程式內更新（Flexible 模式）的完整流程
///
/// 啟動時的自動檢查與設定頁的手動檢查共用同一個實例；
/// 同時觸發時只會執行一次，安裝提示也只出現一次。
class AppUpdateService {
  AppUpdateService({required this._onDownloaded});

  /// 更新下載完成時呼叫，參數為「重啟並安裝」的動作
  final void Function(Future<void> Function() install) _onDownloaded;

  final InAppUpdateFlutter _updater = InAppUpdateFlutter();

  Future<AppUpdateStatus>? _running;

  /// 檢查並下載更新，直到下載結束才回傳；任何錯誤都以 [AppUpdateStatus.failed] 表示
  Future<AppUpdateStatus> downloadUpdate() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<AppUpdateStatus> _run() async {
    try {
      final status = await _checkAndDownload();
      if (status == AppUpdateStatus.downloaded) {
        _onDownloaded(_updater.completeUpdateAndroid);
      }
      return status;
    } catch (e, stack) {
      // 非 Google Play 安裝的環境（模擬器、開發機）也會走到這裡
      appLogger.w('檢查更新失敗', error: e, stackTrace: stack);
      return AppUpdateStatus.failed;
    }
  }

  Future<AppUpdateStatus> _checkAndDownload() async {
    final info = await _updater.checkUpdateAndroid();
    // 先前已下載但選擇「稍後」安裝，不需要重新下載
    if (info.installStatus == InstallStatusAndroid.downloaded) {
      return AppUpdateStatus.downloaded;
    }
    // developerTriggeredUpdateInProgress：App 在下載途中被關閉，重開後接續下載
    return switch (info.updateAvailability) {
      UpdateAvailabilityAndroid.updateAvailable ||
      UpdateAvailabilityAndroid
          .developerTriggeredUpdateInProgress => _download(),
      UpdateAvailabilityAndroid.updateNotAvailable ||
      UpdateAvailabilityAndroid.unknown => AppUpdateStatus.upToDate,
    };
  }

  Future<AppUpdateStatus> _download() async {
    final finished = Completer<AppUpdateStatus>();
    // 必須在開始下載前監聽，否則可能錯過很快完成的下載
    final subscription = _updater.installStateStreamAndroid.listen((state) {
      final status = switch (state.status) {
        InstallStatusAndroid.downloaded => AppUpdateStatus.downloaded,
        InstallStatusAndroid.failed => AppUpdateStatus.failed,
        InstallStatusAndroid.canceled => AppUpdateStatus.canceled,
        _ => null,
      };
      if (status != null && !finished.isCompleted) finished.complete(status);
    });

    try {
      // 使用者在 Play 視窗取消時不會有任何下載事件，必須看回傳值
      return switch (await _updater.startFlexibleUpdateAndroid()) {
        UpdateResultAndroid.success => await finished.future,
        UpdateResultAndroid.userCanceled => AppUpdateStatus.canceled,
        UpdateResultAndroid.inAppUpdateFailed => AppUpdateStatus.failed,
      };
    } finally {
      // 清理監聽與更新結果無關，不讓使用者等待
      unawaited(subscription.cancel());
    }
  }
}
