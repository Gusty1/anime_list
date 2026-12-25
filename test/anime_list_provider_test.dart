import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/anime_list_provider.dart';
import 'package:anime_list/providers/api_provider.dart';
import 'package:anime_list/providers/year_month_provider.dart';
import 'package:anime_list/services/api_service.dart';

import 'helpers/test_helpers.dart';

/// 以攔截器取代真正的網路，回傳指定的結果
Future<List<AnimeItem>> _load(
  String yearMonth,
  void Function(RequestOptions options, RequestInterceptorHandler handler)
  respond,
) {
  final dio = Dio()..interceptors.add(InterceptorsWrapper(onRequest: respond));
  final container = ProviderContainer(
    overrides: [apiServiceProvider.overrideWithValue(ApiService(dio: dio))],
  );
  addTearDown(container.dispose);
  final provider = animeListByYearMonthProvider(yearMonth);
  container.listen(provider, (_, _) {});
  return container.read(provider.future);
}

void main() {
  test('每個年份各自記住選擇的季番', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container
      ..listen(yearMonthProvider('2024'), (_, _) {})
      ..listen(yearMonthProvider('2025'), (_, _) {});

    container.read(yearMonthProvider('2024').notifier).selectMonth('07');

    expect(container.read(yearMonthProvider('2024')), '2024.07');
    expect(container.read(yearMonthProvider('2025')), '2025.01');
  });

  test('載入的動畫帶有完整首播日', () async {
    final list = await _load(
      '2022.01',
      (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: [
            makeItem(name: '空色 Utility', date: '12/31').toJson(),
            makeItem(name: '一般新番', date: '1/9').toJson(),
          ],
        ),
      ),
    );

    expect(list.map((item) => item.date), ['2021/12/31', '2022/1/9']);
  });

  test('該季尚未公布（404）時為空清單', () async {
    final list = await _load(
      '2027.01',
      (options, handler) => handler.reject(
        DioException.badResponse(
          statusCode: 404,
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 404),
        ),
      ),
    );

    expect(list, isEmpty);
  });

  final failures =
      <String, void Function(RequestOptions, RequestInterceptorHandler)>{
        '連線逾時':
            (options, handler) => handler.reject(
              DioException.connectionTimeout(
                timeout: const Duration(seconds: 10),
                requestOptions: options,
              ),
            ),
        '伺服器錯誤':
            (options, handler) => handler.reject(
              DioException.badResponse(
                statusCode: 500,
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 500),
              ),
            ),
        '資料格式不符':
            (options, handler) => handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: '<html></html>',
              ),
            ),
      };
  for (final MapEntry(key: label, value: respond) in failures.entries) {
    test('$label時回報錯誤，而不是空清單', () async {
      await expectLater(_load('2026.10', respond), throwsA(isA<Exception>()));
    });
  }
}
