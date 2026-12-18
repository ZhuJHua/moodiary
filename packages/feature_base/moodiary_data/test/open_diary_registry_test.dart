import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';

void main() {
  test(
    'another editor changing while a slow writer finishes is flushed again',
    () async {
      final registry = OpenDiaryRegistry();
      addTearDown(registry.dispose);
      final slow = Completer<bool>();
      registry.registerFlush(() => slow.future);
      var text = 'before';
      final saved = <String>[];
      registry.registerFlush(() async {
        saved.add(text);
        return true;
      });
      final result = registry.flushPendingEdits();
      await Future<void>.delayed(Duration.zero);
      expect(saved, ['before']);
      text = 'after';
      registry.markEdited();
      slow.complete(true);
      expect(await result, isTrue);
      expect(saved, ['before', 'after']);
    },
  );

  test('exit waits for every editor, even if another has failed', () async {
    final registry = OpenDiaryRegistry();
    addTearDown(registry.dispose);
    final pending = Completer<bool>();
    final unregister = registry.registerFlush(() async => false);
    registry.registerFlush(() => pending.future);

    bool? result;
    final flushing = registry.flushPendingEdits().then((ok) => result = ok);
    unregister();
    await Future<void>.delayed(Duration.zero);
    expect(result, isNull);
    pending.complete(true);
    await flushing;
    expect(result, isFalse);
    expect(await registry.flushPendingEdits(), isTrue);
  });
}
