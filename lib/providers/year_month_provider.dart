import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:anime_list/utils/date_helper.dart';

/// 某個年份目前選擇的季番（例如 `2025.01`）
///
/// 每個年份各自獨立，離開清單頁後重設；今年預設為當季，其他年份從冬番開始。
class YearMonthNotifier extends Notifier<String> {
  YearMonthNotifier(this.year);

  final String year;

  @override
  String build() => DateHelper.defaultYearMonth(year, DateTime.now());

  /// 切換季番，[month] 為兩位數月份（01、04、07、10）
  void selectMonth(String month) => state = '$year.$month';
}

/// 以年份取得目前選擇的季番
final yearMonthProvider = NotifierProvider.autoDispose
    .family<YearMonthNotifier, String, String>(YearMonthNotifier.new);
