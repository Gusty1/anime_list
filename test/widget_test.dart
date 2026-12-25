import 'package:flutter_test/flutter_test.dart';
import 'package:anime_list/utils/date_helper.dart';

import 'helpers/test_helpers.dart';

void main() {
  group('DateHelper.resolveAirDate', () {
    test('補上該季的年份', () {
      expect(DateHelper.resolveAirDate('4/5', '2025.04'), '2025/4/5');
    });

    test('一月番中 12 月先行播出的作品，屬於前一年', () {
      expect(DateHelper.resolveAirDate('12/31', '2022.01'), '2021/12/31');
    });

    test('十月番的 12 月仍是同一年', () {
      expect(DateHelper.resolveAirDate('12/5', '2025.10'), '2025/12/5');
    });

    test('已包含年份的日期維持不變', () {
      expect(DateHelper.resolveAirDate('2025/4/5', '2026.10'), '2025/4/5');
    });

    test('忽略前後空白', () {
      expect(DateHelper.resolveAirDate(' 4/5 ', '2025.04'), '2025/4/5');
    });

    test('日期未定或格式不完整時維持原文字', () {
      expect(DateHelper.resolveAirDate('', '2026.10'), '');
      expect(DateHelper.resolveAirDate('2/', '2026.01'), '2/');
    });
  });

  group('DateHelper.defaultYearMonth', () {
    test('今年預設為當季', () {
      for (final (month, expected) in [
        (1, '2026.01'),
        (3, '2026.01'),
        (4, '2026.04'),
        (9, '2026.07'),
        (12, '2026.10'),
      ]) {
        expect(
          DateHelper.defaultYearMonth('2026', DateTime(2026, month, 25)),
          expected,
        );
      }
    });

    test('其他年份從冬番開始', () {
      expect(
        DateHelper.defaultYearMonth('2025', DateTime(2026, 12, 25)),
        '2025.01',
      );
    });
  });

  group('DateHelper.filterOther', () {
    test('只留下日期未定或無法解析的項目', () {
      final undated = makeItem(name: 'OVA', date: '');
      final incomplete = makeItem(name: '特別篇', date: '2/');

      final result = DateHelper.filterOther([makeItem(), undated, incomplete]);

      expect(result, [undated, incomplete]);
    });
  });

  group('DateHelper.parseAnimeDate', () {
    test('解析 YYYY/MM/DD 格式', () {
      final result = DateHelper.parseAnimeDate('2025/10/01');
      expect(result, isNotNull);
      expect(result!.year, 2025);
      expect(result.month, 10);
      expect(result.day, 1);
    });

    test('缺少年份的 MM/DD，回傳 null', () {
      final result = DateHelper.parseAnimeDate('04/05');
      expect(result, isNull);
    });

    test('格式不合法，回傳 null', () {
      final result = DateHelper.parseAnimeDate('invalid-date');
      expect(result, isNull);
    });
  });

  group('DateHelper.parseAnimeDateWithTime', () {
    test('解析 MM/DD 加時間', () {
      final result = DateHelper.parseAnimeDateWithTime('2025/07/06', '23:00');
      expect(result, isNotNull);
      expect(result!.hour, 23);
      expect(result.minute, 0);
    });

    test('時間格式不合法，回傳 null', () {
      final result = DateHelper.parseAnimeDateWithTime(
        '2025/07/06',
        'bad-time',
      );
      expect(result, isNull);
    });
  });

  group('DateHelper.compareAnimeByDateTime', () {
    final earlier = makeItem(date: '2025/01/01', time: '12:00');
    final later = makeItem(date: '2025/01/02', time: '12:00');

    test('升冪：較早的排前面', () {
      final result = DateHelper.compareAnimeByDateTime(earlier, later);
      expect(result, isNegative);
    });

    test('降冪：較晚的排前面', () {
      final result = DateHelper.compareAnimeByDateTime(
        earlier,
        later,
        descending: true,
      );
      expect(result, isPositive);
    });

    test('相同日期時間，回傳 0', () {
      final same1 = makeItem(date: '2025/03/15', time: '18:30');
      final same2 = makeItem(date: '2025/03/15', time: '18:30');
      final result = DateHelper.compareAnimeByDateTime(same1, same2);
      expect(result, 0);
    });
  });

  group('DateHelper.filterByWeekday', () {
    // 2025/01/06 是星期一（DateTime.monday == 1）
    // 2025/01/07 是星期二（DateTime.tuesday == 2）
    final monday = makeItem(date: '2025/01/06', time: '20:00');
    final tuesday = makeItem(date: '2025/01/07', time: '20:00');
    final allItems = [monday, tuesday];

    test('過濾出星期一的動畫', () {
      final result = DateHelper.filterByWeekday(allItems, DateTime.monday);
      expect(result.length, 1);
      expect(result.first.date, '2025/01/06');
    });

    test('查無符合星期時，回傳空列表', () {
      final result = DateHelper.filterByWeekday(allItems, DateTime.wednesday);
      expect(result, isEmpty);
    });

    test('同天多部動畫依時間升冪排序', () {
      final early = makeItem(date: '2025/01/06', time: '02:00');
      final late_ = makeItem(date: '2025/01/06', time: '23:00');
      final result = DateHelper.filterByWeekday([
        late_,
        early,
      ], DateTime.monday);
      expect(result.first.time, '02:00');
    });
  });
}
