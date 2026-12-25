import 'package:dio/dio.dart';
import 'package:anime_list/models/hitokoto.dart';
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/utils/date_helper.dart';
import 'package:anime_list/utils/logger.dart';
import 'package:anime_list/constants.dart';
// api相關服務
class ApiService {
  final Dio _dio; // ApiService 依賴於 Dio 實例

  // 將 Dio 實例作為參數傳入 constructor (更利於測試)
  ApiService({required this._dio});

  // *** 添加獲取一言的方法 ***
  Future<Hitokoto?> fetchHitokoto() async {
    try {
      // GET 請求動漫名言 API
      final Response<dynamic> response = await _dio.get(hitokotoApiUrl);
      if (response.statusCode == 200) {
        // 檢查響應數據是否是 Map
        if (response.data is Map<String, dynamic>) {
          // 使用 Hitokoto.fromJson 解析響應數據
          return Hitokoto.fromJson(response.data as Map<String, dynamic>);
        } else {
          // 如果數據格式不符合預期，記錄警告
          appLogger.w(
            'Unexpected response data format for Hitokoto: ${response.data}',
          );
          return null;
        }
      } else {
        // 記錄非 200 狀態碼的錯誤
        appLogger.w(
          'Error fetching Hitokoto: Status code ${response.statusCode}',
        );
        return null;
      }
    } on DioException catch (e) {
      // 記錄 Dio 錯誤
      appLogger.e('Dio error during fetchHitokoto:', error: e);
      // 根據錯誤類型進行更精細的處理 (可選)
      return null;
    } catch (e) {
      // 記錄其他未知錯誤
      appLogger.e('Unexpected error during fetchHitokoto:', error: e);
      return null;
    }
  }

  /// 取得指定季番（`YYYY.MM`）的動漫清單
  ///
  /// 尚未公布的季番（404）回傳空清單；逾時、伺服器或格式錯誤則拋出例外，
  /// 讓畫面能區分「沒有資料」與「載入失敗」。
  Future<List<AnimeItem>> fetchAnimeInfoByYearMonth(String yearMonth) async {
    try {
      final response = await _dio.get<dynamic>(
        '$animeInfoBaseUrl$yearMonth.json',
      );
      final data = response.data;
      if (data is! List<dynamic>) {
        throw FormatException('季番資料不是清單: ${data.runtimeType}');
      }

      return data.map((json) {
        final item = AnimeItem.fromJson(json as Map<String, dynamic>);
        return item.copyWith(
          date: DateHelper.resolveAirDate(item.date, yearMonth),
        );
      }).toList();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return [];
      rethrow;
    }
  }
}
