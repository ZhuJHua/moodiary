import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';

void main() {
  group('SyncPendingState', () {
    test('empty state reports isEmpty and equals default constructor', () {
      expect(SyncPendingState.empty.isEmpty, isTrue);
      expect(const SyncPendingState(), equals(SyncPendingState.empty));
      expect(
        const SyncPendingState().hashCode,
        equals(SyncPendingState.empty.hashCode),
      );
    });

    test('deep equality and hashCode ignore set insertion order', () {
      final newA = <String>{'d1', 'd2'};
      final newB = <String>{'d2', 'd1'};
      final updateA = <String>{'d3', 'd4'};
      final updateB = <String>{'d4', 'd3'};
      final newCatA = <String>{'c1', 'c2'};
      final newCatB = <String>{'c2', 'c1'};
      final updateCatA = <String>{'c3', 'c4'};
      final updateCatB = <String>{'c4', 'c3'};

      final a = SyncPendingState(
        newDiaryIds: newA,
        updateDiaryIds: updateA,
        newCategoryIds: newCatA,
        updateCategoryIds: updateCatA,
      );
      final b = SyncPendingState(
        newDiaryIds: newB,
        updateDiaryIds: updateB,
        newCategoryIds: newCatB,
        updateCategoryIds: updateCatB,
      );
      final c = a.copyWith(newDiaryIds: const {'d1'});

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.isEmpty, isFalse);
      expect(a, isNot(equals(c)));
      expect(c.updateDiaryIds, equals({'d3', 'd4'}));
      expect(c.newCategoryIds, equals({'c1', 'c2'}));
      expect(c.updateCategoryIds, equals({'c3', 'c4'}));
    });
  });

  group('SyncPendingTracker', () {
    test('tracks begin, completeDiary, completeCategory and clear', () {
      final container = ProviderContainer.test(retry: (_, _) => null);
      final states = <SyncPendingState>[];
      container.listen(syncPendingStateProvider, (_, next) => states.add(next));

      expect(container.read(syncPendingStateProvider), SyncPendingState.empty);

      final notifier = container.read(syncPendingStateProvider.notifier);
      notifier.begin(
        newDiaryIds: {'d1', 'd2'},
        updateDiaryIds: {'d2', 'd3'},
        newCategoryIds: {'c1'},
        updateCategoryIds: {'c2'},
      );

      expect(
        container.read(syncPendingStateProvider),
        const SyncPendingState(
          newDiaryIds: {'d1', 'd2'},
          updateDiaryIds: {'d2', 'd3'},
          newCategoryIds: {'c1'},
          updateCategoryIds: {'c2'},
        ),
      );

      // No-op when absent
      final countBefore = states.length;
      notifier.completeDiary('missing');
      notifier.completeCategory('missing');
      expect(states.length, countBefore);

      // Removes diary from both new and update sets without altering categories
      notifier.completeDiary('d2');
      expect(
        container.read(syncPendingStateProvider),
        const SyncPendingState(
          newDiaryIds: {'d1'},
          updateDiaryIds: {'d3'},
          newCategoryIds: {'c1'},
          updateCategoryIds: {'c2'},
        ),
      );

      // Removes category without altering diaries
      notifier.completeCategory('c1');
      expect(
        container.read(syncPendingStateProvider),
        const SyncPendingState(
          newDiaryIds: {'d1'},
          updateDiaryIds: {'d3'},
          newCategoryIds: {},
          updateCategoryIds: {'c2'},
        ),
      );

      notifier.clear();
      expect(container.read(syncPendingStateProvider), SyncPendingState.empty);
      expect(container.read(syncPendingStateProvider).isEmpty, isTrue);

      final countAfterClear = states.length;
      notifier.clear();
      expect(states.length, countAfterClear);
    });
  });
}
