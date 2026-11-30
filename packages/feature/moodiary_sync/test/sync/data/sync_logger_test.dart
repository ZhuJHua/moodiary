import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_sync/moodiary_sync.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('sync-logger-');
    PlatformService.get().applicationSupportPath = tempDir.path;
    addTearDown(() => tempDir.deleteSync(recursive: true));
  });

  test(
    'reads disk events with an isolate-bound listener and open sink',
    () async {
      final logger = await SyncLogger.create();
      addTearDown(logger.dispose);
      final port = ReceivePort();
      addTearDown(port.close);
      final subscription = logger.events.listen((event) {
        port.sendPort.send(event.kind);
      });
      addTearDown(subscription.cancel);

      final day = DateTime(2026, 1, 3);
      final events = [
        SyncEvent(at: day, level: .info, kind: .syncStart),
        SyncEvent(
          at: day.add(const Duration(seconds: 1)),
          level: .info,
          kind: .syncEnd,
          payload: {'direction': 'sync'},
        ),
      ];
      events.forEach(logger.log);

      final loaded = await logger.readDay(day);
      expect(
        loaded.map((event) => event.toJson()),
        events.map((e) => e.toJson()),
      );
      expect(
        File('${tempDir.path}/sync_logs/sync-2026-01-03.jsonl').existsSync(),
        isTrue,
      );
    },
  );

  test('reads valid sibling lines around malformed UTF-8 and JSON', () async {
    final logger = await SyncLogger.create();
    addTearDown(logger.dispose);
    final day = DateTime(2026, 1, 2);
    final first = SyncEvent(at: day, level: .info, kind: .syncStart);
    final last = SyncEvent(at: day, level: .info, kind: .syncEnd);
    final file = File('${tempDir.path}/sync_logs/sync-2026-01-02.jsonl');
    await file.writeAsBytes([
      ...utf8.encode('${jsonEncode(first.toJson())}\n'),
      0xe2,
      0x82,
      0x0a,
      ...utf8.encode('{"at":\n${jsonEncode(last.toJson())}\n'),
    ]);

    final loaded = await logger.readDay(day);
    expect(loaded.map((event) => event.toJson()), [
      first.toJson(),
      last.toJson(),
    ]);
  });

  test('memory days are unique, local, mutable and newest first', () async {
    final logger = SyncLogger.memory();
    addTearDown(logger.dispose);
    final empty = await logger.availableDays();
    final today = DateTime.now();
    empty.insert(0, today);

    final older = DateTime(2026, 1, 2);
    final newer = DateTime(2026, 1, 3);
    for (final at in [older, newer.toUtc(), DateTime(2026, 1, 3, 23)]) {
      logger.log(SyncEvent(at: at, level: .info, kind: .manifestRead));
    }

    final days = await logger.availableDays();
    expect(days, [newer, older]);
    days.insert(0, today);
    expect(days, [today, newer, older]);
  });
}
