import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:anime_list/providers/favorite_provider.dart';
import 'package:anime_list/services/anime_database_service.dart';

import 'helpers/test_helpers.dart';

/// 收藏規則與資料庫升級，全部跑在真正的 SQLite 上
void main() {
  setUp(useTemporaryDatabase);

  group('收藏', () {
    late ProviderContainer container;

    setUp(() async {
      container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(favoriteProvider.future);
    });

    test('切換一次為收藏，再切換一次為取消', () async {
      final item = makeItem();
      final notifier = container.read(favoriteProvider.notifier);

      expect(await notifier.toggle(item), isTrue);
      expect(await container.read(favoriteProvider.future), [item]);

      expect(await notifier.toggle(item), isFalse);
      expect(await container.read(favoriteProvider.future), isEmpty);
    });

    test('取消後再收藏，日期維持不變', () async {
      final item = makeItem(date: '2025/4/5');
      final notifier = container.read(favoriteProvider.notifier);

      for (var i = 0; i < 3; i++) {
        await notifier.toggle(item);
        await container.read(favoriteProvider.future);
      }

      final favorites = await container.read(favoriteProvider.future);
      expect(favorites.single.date, '2025/4/5');
    });

    test('同名不同季各自獨立', () async {
      final season2 = makeItem(name: 'OVERLORD', season: '2');
      final season3 = makeItem(name: 'OVERLORD', season: '3');
      final notifier = container.read(favoriteProvider.notifier);

      await notifier.toggle(season2);
      await container.read(favoriteProvider.future);
      expect(container.read(favoriteKeysProvider), {season2.key});

      await notifier.toggle(season3);
      await container.read(favoriteProvider.future);
      await notifier.toggle(season3);

      expect(await container.read(favoriteProvider.future), [season2]);
    });

    test('依首播時間由新到舊排序', () async {
      final older = makeItem(name: 'A', date: '2024/12/31');
      final newer = makeItem(name: 'B', date: '2025/1/2');
      final notifier = container.read(favoriteProvider.notifier);

      await notifier.toggle(older);
      await container.read(favoriteProvider.future);
      await notifier.toggle(newer);

      expect(await container.read(favoriteProvider.future), [newer, older]);
    });

    test('清空所有收藏', () async {
      final notifier = container.read(favoriteProvider.notifier);
      await notifier.toggle(makeItem());

      await notifier.clear();

      expect(await container.read(favoriteProvider.future), isEmpty);
    });
  });

  group('searchFavorites', () {
    final re = makeItem(name: 'Re:從零開始');
    final overlord = makeItem(name: 'OVERLORD');

    test('名稱包含關鍵字即符合，不分大小寫', () {
      expect(searchFavorites([re, overlord], 'over'), [overlord]);
    });

    test('空白關鍵字回傳全部', () {
      expect(searchFavorites([re, overlord], '  '), [re, overlord]);
    });
  });

  group('資料庫升級', () {
    const v1Columns =
        'name TEXT PRIMARY KEY, date TEXT, time TEXT, carrier TEXT, '
        'season TEXT, originalName TEXT, img TEXT, description TEXT, '
        'official TEXT';

    /// 建立舊版資料庫，模擬使用者手機上的既有收藏
    Future<void> createOldDatabase(
      int version,
      String columns,
      List<Map<String, Object?>> rows,
    ) async {
      final db = await databaseFactory.openDatabase(
        join(await databaseFactory.getDatabasesPath(), 'anime_database.db'),
        options: OpenDatabaseOptions(
          version: version,
          onCreate:
              (db, _) => db.execute('CREATE TABLE anime_items ($columns)'),
        ),
      );
      for (final row in rows) {
        await db.insert('anime_items', row);
      }
      await db.close();
    }

    Future<AnimeDatabaseService> openCurrentDatabase() async {
      final service = AnimeDatabaseService();
      addTearDown(service.close);
      return service;
    }

    test('v2 升級後保留所有欄位', () async {
      final item = makeItem().copyWith(pv: 'https://youtu.be/1EeNEWgRKVE');
      await createOldDatabase(2, '$v1Columns, pv TEXT', [item.toJson()]);

      final service = await openCurrentDatabase();

      expect(await service.getAllAnimeItems(), [item]);
    });

    test('升級後的資料庫可以同時收藏同名不同季', () async {
      final season2 = makeItem(season: '2');
      final season3 = makeItem(season: '3');
      await createOldDatabase(2, '$v1Columns, pv TEXT', [season2.toJson()]);
      final service = await openCurrentDatabase();

      await service.insertAnimeItem(season3);

      expect(
        await service.getAllAnimeItems(),
        unorderedEquals([season2, season3]),
      );
    });

    test('開啟失敗後，不必重啟 App 就能重試', () async {
      final file = File(
        join(await databaseFactory.getDatabasesPath(), 'anime_database.db'),
      );
      await file.create(recursive: true);
      await file.writeAsString('不是資料庫' * 200);
      final service = await openCurrentDatabase();
      await expectLater(service.getAllAnimeItems(), throwsException);

      await file.delete();

      expect(await service.getAllAnimeItems(), isEmpty);
    });

    test('v1 可以直接升級到最新版', () async {
      final item = makeItem();
      await createOldDatabase(1, v1Columns, [item.toJson()..remove('pv')]);

      final service = await openCurrentDatabase();

      expect(await service.getAllAnimeItems(), [item]);
    });

    test('還原被舊版寫壞的日期，正常與未定的日期不變', () async {
      const datesBeforeAndAfter = {
        '2026/2025/4/5': '2025/4/5',
        '/2025/10/12': '2025/10/12',
        '2026/2026/2024/1/9': '2024/1/9',
        '2025/7/6': '2025/7/6',
        '2025/': '2025/',
      };
      await createOldDatabase(2, '$v1Columns, pv TEXT', [
        for (final date in datesBeforeAndAfter.keys)
          makeItem(name: date, date: date).toJson(),
      ]);

      final service = await openCurrentDatabase();

      final dates = {
        for (final item in await service.getAllAnimeItems())
          item.name: item.date,
      };
      expect(dates, datesBeforeAndAfter);
    });

    test('season 為 NULL 的舊收藏，升級後仍可取消收藏', () async {
      await createOldDatabase(2, '$v1Columns, pv TEXT', [
        makeItem().toJson()..['season'] = null,
      ]);
      final service = await openCurrentDatabase();

      final item = (await service.getAllAnimeItems()).single;

      expect(await service.deleteAnimeItem(item), 1);
    });
  });
}
