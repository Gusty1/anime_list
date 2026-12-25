import 'package:anime_list/models/anime_item.dart';
import 'logger.dart';

/// 日期解析與排序的工具類別
/// 集中管理所有與動漫日期相關的邏輯，避免散落在各個 Widget 中重複實作
class DateHelper {
  DateHelper._(); // 防止外部實例化

  /// 一月番中，首播月份不早於此月的作品是前一年先行播出
  static const int _earlyPremiereMonth = 10;

  /// 依所屬季番 [yearMonth]（`YYYY.MM`）為 API 的 `M/D` 補上年份
  ///
  /// 日期未定或格式不完整時原樣回傳，由 [filterOther] 歸入「其他」。
  static String resolveAirDate(String date, String yearMonth) {
    final monthDay = date.trim();
    final match = RegExp(r'^(\d{1,2})/\d{1,2}$').firstMatch(monthDay);
    if (match == null) return date;

    final [year, seasonMonth] = yearMonth.split('.').map(int.parse).toList();
    final month = int.parse(match.group(1)!);
    final isPreviousYear = seasonMonth == 1 && month >= _earlyPremiereMonth;
    return '${isPreviousYear ? year - 1 : year}/$monthDay';
  }

  /// 進入某年份時預設顯示的季番：今年為當季，其他年份從冬番開始
  static String defaultYearMonth(String year, DateTime now) {
    if (year != '${now.year}') return '$year.01';
    final seasonMonth = (now.month - 1) ~/ 3 * 3 + 1;
    return '$year.${seasonMonth.toString().padLeft(2, '0')}';
  }

  /// 解析 `YYYY/MM/DD` 格式的首播日，解析失敗時回傳 null
  static DateTime? parseAnimeDate(String date) {
    try {
      final parts = date.split('/');
      if (parts.length != 3) return null;

      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    } catch (e) {
      appLogger.d('DateHelper: 解析日期 "$date" 失敗 - $e');
      return null;
    }
  }

  /// 解析動漫日期與時間字串為 DateTime
  ///
  /// 時間格式為 `HH:mm`
  static DateTime? parseAnimeDateWithTime(String date, String time) {
    try {
      final dateTime = parseAnimeDate(date);
      if (dateTime == null) return null;

      final timeParts = time.split(':');
      if (timeParts.length != 2) return null;

      return DateTime(
        dateTime.year,
        dateTime.month,
        dateTime.day,
        int.parse(timeParts[0]),
        int.parse(timeParts[1]),
      );
    } catch (e) {
      appLogger.d('DateHelper: 解析日期時間 "$date $time" 失敗 - $e');
      return null;
    }
  }

  /// 比較兩個動漫項目的日期時間，用於排序
  ///
  /// [descending] 為 true 時由新到舊排序（收藏頁）；
  /// 為 false 時由舊到新（列表頁）。
  static int compareAnimeByDateTime(
    AnimeItem a,
    AnimeItem b, {
    bool descending = false,
  }) {
    try {
      final dateTimeA = parseAnimeDateWithTime(a.date, a.time);
      final dateTimeB = parseAnimeDateWithTime(b.date, b.time);

      // 無法解析的項目排到最後
      if (dateTimeA == null && dateTimeB == null) return 0;
      if (dateTimeA == null) return 1;
      if (dateTimeB == null) return -1;

      return descending
          ? dateTimeB.compareTo(dateTimeA)
          : dateTimeA.compareTo(dateTimeB);
    } catch (e) {
      appLogger.d('DateHelper: 排序比較 "${a.name}" 和 "${b.name}" 時發生錯誤 - $e');
      return 0;
    }
  }

  /// 根據星期幾過濾動漫列表
  ///
  /// [weekday] 使用 `DateTime.monday` ~ `DateTime.sunday` 常數
  static List<AnimeItem> filterByWeekday(List<AnimeItem> list, int weekday) {
    final filteredList =
        list.where((item) {
          final date = parseAnimeDate(item.date);
          if (date == null) return false;
          return date.weekday == weekday;
        }).toList();

    // 過濾後依日期時間由舊到新排序
    filteredList.sort((a, b) => compareAnimeByDateTime(a, b));

    return filteredList;
  }

  /// 過濾出「其他」類別的動漫：date 為空或無法解析為有效日期的項目
  ///
  /// 適用於無法歸入星期一~日的資料，例如 OVA、特別篇、日期未定等。
  static List<AnimeItem> filterOther(List<AnimeItem> list) {
    final filteredList =
        list.where((item) {
          if (item.date.isEmpty) return true;
          final date = parseAnimeDate(item.date);
          return date == null;
        }).toList();

    return filteredList;
  }
}
