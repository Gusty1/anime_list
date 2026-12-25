import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/services/app_update_service.dart';
import 'package:anime_list/widgets/install_update_dialog.dart';

/// [AppUpdateService] 的 Provider（全域單一實例，自動與手動檢查共用）
final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(onDownloaded: showInstallUpdateDialog),
);
