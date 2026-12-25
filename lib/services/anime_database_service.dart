import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:anime_list/models/anime_item.dart';

/// SQLite 收藏資料庫服務
///
/// 生命週期完全交由 [animeDatabaseServiceProvider]（keepAlive: true）管理，
/// 不再自行維護靜態 Singleton，方便測試時注入 mock 實例。
class AnimeDatabaseService {
  // 使用 Future 快取模式確保 openDatabase 只被呼叫一次。
  // 即使多個協程同時呼叫 _getDatabase()，第一個呼叫會建立 Future 並賦值給
  // _dbFuture，後續呼叫只是 await 同一個 Future，不會重複開啟資料庫。
  Future<Database>? _dbFuture;

  static const String _dbName = 'anime_database.db';

  // v1 → 原始 schema（9 個欄位）
  // v2 → 新增 pv TEXT 欄位
  // v3 → 主鍵由 name 改為 (name, season)，同名不同季可分別收藏
  static const int _dbVersion = 3;
  static const String _tableName = 'anime_items';

  static const String name = 'name'; // TEXT，與 season 組成主鍵
  static const String date = 'date'; // TEXT
  static const String time = 'time'; // TEXT
  static const String carrier = 'carrier'; // TEXT
  static const String season = 'season'; // TEXT，與 name 組成主鍵
  static const String originalName = 'originalName'; // TEXT
  static const String img = 'img'; // TEXT
  static const String description = 'description'; // TEXT
  static const String official = 'official'; // TEXT
  static const String pv = 'pv'; // TEXT NULLABLE

  /// 取得資料庫實例，如果不存在則開啟並建表。
  ///
  /// 透過快取 [_dbFuture] 確保 [openDatabase] 只被呼叫一次。
  /// 即使多個非同步呼叫同時進入此方法，也只有第一個呼叫會觸發 openDatabase，
  /// 其餘呼叫等待同一個 Future 完成，不會產生重複初始化的競態條件。
  Future<Database> _getDatabase() {
    _dbFuture ??= _openDatabase();
    return _dbFuture!;
  }

  Future<Database> _openDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, _dbName);
      return await openDatabase(
        path,
        version: _dbVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    } catch (_) {
      // 不快取失敗的結果，讓使用者重新載入時可以再試一次
      _dbFuture = null;
      rethrow;
    }
  }

  /// 首次安裝時建表（包含全部欄位）
  Future<void> _onCreate(Database db, int version) => _createTable(db);

  /// 全新安裝與 v3 升級共用。日後新增欄位時，`ALTER TABLE` 只能對已是 v3 以上的
  /// 資料庫執行（`oldVersion >= 3`），否則從 v1、v2 直接升級會重複新增欄位而失敗。
  Future<void> _createTable(Database db) async {
    await db.execute('''
      CREATE TABLE $_tableName (
        $name TEXT NOT NULL,
        $date TEXT,
        $time TEXT,
        $carrier TEXT,
        $season TEXT NOT NULL,
        $originalName TEXT,
        $img TEXT,
        $description TEXT,
        $official TEXT,
        $pv TEXT,
        PRIMARY KEY ($name, $season)
      )
    ''');
  }

  /// 資料庫升版遷移
  ///
  /// v1 → v2：新增 pv 欄位（nullable，預設 NULL）
  /// v2 → v3：重建資料表以更換主鍵，並還原舊版寫壞的首播日
  ///
  /// 舊手機升級 App 後會走此路徑，既有收藏資料會完整保留。
  /// sqflite 會將整個升級包在同一個 transaction，中途失敗不會遺失資料。
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $_tableName ADD COLUMN $pv TEXT');
    }
    if (oldVersion < 3) {
      await _changePrimaryKeyToNameAndSeason(db);
      await _repairAirDates(db);
    }
  }

  /// SQLite 無法直接修改主鍵，必須建立新表後搬移資料
  Future<void> _changePrimaryKeyToNameAndSeason(Database db) async {
    const oldTable = '${_tableName}_v2';
    const otherColumns =
        '$date, $time, $carrier, $originalName, $img, $description, '
        '$official, $pv';

    await db.execute('ALTER TABLE $_tableName RENAME TO $oldTable');
    await _createTable(db);
    await db.execute('''
      INSERT INTO $_tableName ($name, $season, $otherColumns)
      SELECT $name, COALESCE($season, ''), $otherColumns FROM $oldTable
      WHERE $name IS NOT NULL
    ''');
    await db.execute('DROP TABLE $oldTable');
  }

  /// 還原被舊版重複加上年份的首播日，例如 `2026/2025/4/5` → `2025/4/5`
  Future<void> _repairAirDates(Database db) async {
    final brokenRows = await db.query(
      _tableName,
      columns: [name, season, date],
      where: "$date LIKE '%/%/%/%'",
    );
    for (final row in brokenRows) {
      final airDate = RegExp(
        r'\d{4}/\d{1,2}/\d{1,2}$',
      ).stringMatch(row[date] as String);
      if (airDate == null) continue;
      await db.update(
        _tableName,
        {date: airDate},
        where: _isSameAnime,
        whereArgs: [row[name], row[season]],
      );
    }
  }

  static const String _isSameAnime = '$name = ? AND $season = ?';

  Future<int> insertAnimeItem(AnimeItem item) async {
    final db = await _getDatabase();
    return await db.insert(
      _tableName,
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<AnimeItem>> getAllAnimeItems() async {
    final db = await _getDatabase();
    final List<Map<String, dynamic>> maps = await db.query(_tableName);
    return List.generate(maps.length, (i) {
      return AnimeItem.fromJson(maps[i]);
    });
  }

  Future<int> deleteAnimeItem(AnimeItem item) async {
    final db = await _getDatabase();
    return db.delete(
      _tableName,
      where: _isSameAnime,
      whereArgs: [item.name, item.season],
    );
  }

  Future<int> clearAllAnimeItems() async {
    final db = await _getDatabase();
    final int rowsAffected = await db.delete(_tableName);

    return rowsAffected;
  }

  Future<void> close() async {
    if (_dbFuture == null) return;
    final db = await _dbFuture!;
    if (db.isOpen) {
      await db.close();
    }
    _dbFuture = null;
  }
}
