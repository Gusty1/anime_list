import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:anime_list/main.dart' show lightTheme;
import 'package:anime_list/models/anime_item.dart';
import 'package:anime_list/providers/anime_database_provider.dart';
import 'package:anime_list/services/anime_database_service.dart';

/// 建立測試用的 AnimeItem
AnimeItem makeItem({
  String name = 'Test Anime',
  String date = '2025/4/5',
  String time = '23:00',
  String season = '1',
  String official = '',
}) {
  return AnimeItem(
    name: name,
    date: date,
    time: time,
    carrier: 'Novel',
    season: season,
    originalName: 'テスト',
    img: 'test.jpg',
    description: 'desc',
    official: official,
  );
}

/// 記憶體版收藏資料庫，供 Widget 測試使用（假時鐘下無法等待真正的 SQLite）
class InMemoryAnimeDatabase implements AnimeDatabaseService {
  InMemoryAnimeDatabase([List<AnimeItem> items = const []])
    : rows = {for (final item in items) item.key: item};

  final Map<AnimeKey, AnimeItem> rows;
  bool writeFails = false;
  bool readFails = false;

  @override
  Future<int> insertAnimeItem(AnimeItem item) async {
    if (writeFails) throw Exception('disk full');
    if (rows.containsKey(item.key)) return 0;
    rows[item.key] = item;
    return 1;
  }

  @override
  Future<List<AnimeItem>> getAllAnimeItems() async {
    if (readFails) throw Exception('disk error');
    return rows.values.toList();
  }

  @override
  Future<int> deleteAnimeItem(AnimeItem item) async =>
      rows.remove(item.key) == null ? 0 : 1;

  @override
  Future<int> clearAllAnimeItems() async {
    final count = rows.length;
    rows.clear();
    return count;
  }

  @override
  Future<void> close() async {}
}

ProviderContainer containerWith(InMemoryAnimeDatabase database) {
  final container = ProviderContainer(
    overrides: [animeDatabaseServiceProvider.overrideWithValue(database)],
  );
  addTearDown(container.dispose);
  return container;
}

/// 顯示指定畫面並等待資料載入
Future<void> pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget screen, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: theme ?? lightTheme,
        home: Scaffold(body: screen),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// 載入動畫會持續排程計時器，結束前先移除畫面並讓計時器跑完
Future<void> disposeScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

/// 讓 sqflite 改用桌面版 SQLite，並把資料庫放在每個測試獨立的暫存目錄
Future<void> useTemporaryDatabase() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final directory = await Directory.systemTemp.createTemp('anime_list_test');
  await databaseFactory.setDatabasesPath(directory.path);
  addTearDown(() => directory.delete(recursive: true));
}

void mockMethodChannel(
  String name,
  Future<Object?> Function(MethodCall call) handler,
) {
  final channel = MethodChannel(name);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, handler);
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

/// 記錄顯示過的 Toast 文字
List<String> mockToast() {
  final messages = <String>[];
  mockMethodChannel('PonnamKarthik/fluttertoast', (call) async {
    if (call.method == 'showToast') {
      messages.add((call.arguments as Map)['msg'] as String);
    }
    return true;
  });
  return messages;
}

/// 模擬 Google Play 的更新回應
class FakePlayStore {
  FakePlayStore({
    this.updateAvailability = available,
    this.installStatus = 0,
    this.startResult = accepted,
  }) {
    mockMethodChannel('in_app_update_flutter', (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'checkForUpdateAndroid':
          if (checkFails) throw PlatformException(code: 'CHECK_UPDATE_FAILED');
          return {
            'updateAvailability': updateAvailability,
            'availableVersionCode': 99,
            'updatePriority': 0,
            'clientVersionStalenessDays': null,
            'isImmediateUpdateAllowed': true,
            'isFlexibleUpdateAllowed': true,
            'installStatus': installStatus,
          };
        case 'startFlexibleUpdateAndroid':
          return startResult;
      }
      return null;
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      _installStateChannel,
      MockStreamHandler.inline(
        onListen: (_, events) {
          _events = events;
        },
      ),
    );
    addTearDown(
      () => messenger.setMockStreamHandler(_installStateChannel, null),
    );
  }

  static const _installStateChannel = EventChannel(
    'in_app_update_flutter/installStateAndroid',
  );

  // 取自 Play Core app-update 2.1.0，不是套件的對照表（兩者不一致）
  static const notAvailable = 1;
  static const available = 2;
  static const inProgress = 3;
  static const accepted = 0;
  static const declined = 1;
  static const statusDownloading = 2;
  static const statusFailed = 5;
  static const statusCanceled = 6;
  static const statusDownloaded = 11;

  final int updateAvailability;
  final int installStatus;
  final int startResult;
  final List<String> calls = [];
  bool checkFails = false;
  MockStreamHandlerEventSink? _events;

  void emitInstallStatus(int status) => _events!.success({
    'status': status,
    'bytesDownloaded': 1,
    'totalBytesToDownload': 1,
  });
}
