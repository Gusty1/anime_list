import 'package:anime_list/constants.dart';

/// 同一部作品的識別：名稱會跨季重複，必須連同季度一起比對
typedef AnimeKey = (String name, String season);

/// 動漫資訊的資料模型
/// 用於存放從 API 或本地資料庫取得的動漫項目資訊
class AnimeItem {
  final String name;

  /// 首播日，格式為 `YYYY/M/D`；日期未定時為空字串或原始文字
  final String date;
  final String time;
  final String carrier;
  final String season;
  final String originalName;
  final String img;
  final String description;
  final String official;

  /// PV 影片網址（YouTube），可為 null 表示無 PV
  final String? pv;

  const AnimeItem({
    required this.name,
    required this.date,
    required this.time,
    required this.carrier,
    required this.season,
    required this.originalName,
    required this.img,
    required this.description,
    required this.official,
    this.pv,
  });

  // ---------------------------------------------------------------------------
  // 計算屬性 (Computed Getters)
  // ---------------------------------------------------------------------------

  AnimeKey get key => (name, season);

  /// 不含年份的首播日（`M/D`），供已標明年份的季番清單使用
  String get monthDay => date.replaceFirst(RegExp(r'^\d{4}/'), '');

  /// 完整的圖片 URL，自動判斷是否需要加上基底路徑
  String get fullImageUrl => img.startsWith('http') ? img : '$imageBaseUrl$img';

  /// 是否有 PV 影片
  bool get hasPv => pv != null && pv!.isNotEmpty;

  /// 將英文的原作類型轉換為中文顯示文字
  String get displayCarrier {
    switch (carrier) {
      case 'Novel':
        return '小說';
      case 'Comic':
        return '漫畫';
      case 'Original':
        return '原創';
      case 'Game':
        return '遊戲';
      default:
        return carrier;
    }
  }

  // ---------------------------------------------------------------------------
  // 序列化 / 反序列化
  // ---------------------------------------------------------------------------

  /// 從 API 的 JSON 或 SQLite 的資料列建立 AnimeItem
  factory AnimeItem.fromJson(Map<String, dynamic> json) {
    return AnimeItem(
      name: (json['name'] as String?) ?? '',
      date: (json['date'] as String?) ?? '',
      time: (json['time'] as String?) ?? '',
      carrier: (json['carrier'] as String?) ?? '',
      season: json['season']?.toString() ?? '',
      originalName: (json['originalName'] as String?) ?? '',
      img: (json['img'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      official: json['official']?.toString() ?? '',
      pv: json['pv'] as String?,
    );
  }

  /// 轉換為 Map，用於寫入 SQLite
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'date': date,
      'time': time,
      'carrier': carrier,
      'season': season,
      'originalName': originalName,
      'img': img,
      'description': description,
      'official': official,
      'pv': pv,
    };
  }

  // ---------------------------------------------------------------------------
  // copyWith / 相等性 / toString
  // ---------------------------------------------------------------------------

  /// 複製並修改部分欄位的便捷方法
  AnimeItem copyWith({
    String? name,
    String? date,
    String? time,
    String? carrier,
    String? season,
    String? originalName,
    String? img,
    String? description,
    String? official,
    String? pv,
  }) {
    return AnimeItem(
      name: name ?? this.name,
      date: date ?? this.date,
      time: time ?? this.time,
      carrier: carrier ?? this.carrier,
      season: season ?? this.season,
      originalName: originalName ?? this.originalName,
      img: img ?? this.img,
      description: description ?? this.description,
      official: official ?? this.official,
      pv: pv ?? this.pv,
    );
  }

  /// 覆寫相等性判斷，配合 Riverpod 3 的 `==` 過濾機制
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AnimeItem &&
        other.name == name &&
        other.date == date &&
        other.time == time &&
        other.carrier == carrier &&
        other.season == season &&
        other.originalName == originalName &&
        other.img == img &&
        other.description == description &&
        other.official == official &&
        other.pv == pv;
  }

  @override
  int get hashCode {
    return Object.hash(
      name,
      date,
      time,
      carrier,
      season,
      originalName,
      img,
      description,
      official,
      pv,
    );
  }

  @override
  String toString() {
    return 'AnimeItem(name: $name, date: $date, time: $time, '
        'carrier: $carrier, season: $season, originalName: $originalName, '
        'img: $img, description: $description, official: $official, pv: $pv)';
  }
}
