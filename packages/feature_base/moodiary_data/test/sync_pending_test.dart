import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';

void main() {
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
