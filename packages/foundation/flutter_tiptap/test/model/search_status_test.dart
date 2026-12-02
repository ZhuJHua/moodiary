import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart';

void main() {
  group('SearchStatus equality', () {
    test('compares query, total, current, and complete by value', () {
      final total = int.parse('3');
      final base = SearchStatus(
        query: 'needle',
        total: total,
        current: 1,
        complete: true,
      );
      final same = SearchStatus(
        query: 'needle',
        total: total,
        current: 1,
        complete: true,
      );

      expect(base, equals(same));
      expect(base.hashCode, equals(same.hashCode));

      expect(
        base,
        isNot(
          equals(
            const SearchStatus(
              query: 'other',
              total: 3,
              current: 1,
              complete: true,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const SearchStatus(
              query: 'needle',
              total: 4,
              current: 1,
              complete: true,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const SearchStatus(
              query: 'needle',
              total: 3,
              current: 2,
              complete: true,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const SearchStatus(
              query: 'needle',
              total: 3,
              current: 1,
              complete: false,
            ),
          ),
        ),
      );
    });

    test('ValueNotifier deduplicates identical SearchStatus updates', () {
      final notifier = ValueNotifier<SearchStatus>(
        const SearchStatus(query: 'a', total: 2, current: 1, complete: true),
      );
      addTearDown(notifier.dispose);

      var hits = 0;
      notifier.addListener(() => hits += 1);

      notifier.value = SearchStatus(
        query: 'a',
        total: int.parse('2'),
        current: 1,
        complete: true,
      );
      expect(hits, 0);

      notifier.value = const SearchStatus(
        query: 'b',
        total: 2,
        current: 1,
        complete: true,
      );
      expect(hits, 1);

      notifier.value = const SearchStatus(
        query: 'b',
        total: 3,
        current: 1,
        complete: true,
      );
      expect(hits, 2);

      notifier.value = const SearchStatus(
        query: 'b',
        total: 3,
        current: 2,
        complete: true,
      );
      expect(hits, 3);

      notifier.value = const SearchStatus(
        query: 'b',
        total: 3,
        current: 2,
        complete: false,
      );
      expect(hits, 4);
    });

    test('TiptapController.searchStatus does not re-notify when status is unchanged', () async {
      final schema = Schema.standard();
      final doc = schema.node(
        'doc',
        content: [
          schema.node(
            'paragraph',
            content: [schema.node('text', text: 'foo bar foo baz qux')],
          ),
        ],
      );
      final controller = TiptapController(doc: doc);
      addTearDown(controller.dispose);

      controller.startSearch('foo');
      await controller.searchComplete;
      await Future<void>.delayed(Duration.zero);

      expect(
        controller.searchStatus.value,
        const SearchStatus(query: 'foo', total: 2, current: 1, complete: true),
      );

      // Move caret to a non-match position so current becomes 0.
      controller.setSelection(const TextSelection(13));
      expect(
        controller.searchStatus.value,
        const SearchStatus(query: 'foo', total: 2, current: 0, complete: true),
      );

      var notifications = 0;
      controller.searchStatus.addListener(() => notifications += 1);

      // Moving between other non-match positions keeps SearchStatus equal.
      controller.setSelection(const TextSelection(14));
      controller.setSelection(const TextSelection(15));
      controller.setSelection(const TextSelection(16));
      expect(notifications, 0);

      // Navigating to a match changes `current` and notifies once.
      controller.findNext();
      expect(notifications, 1);
      expect(controller.searchStatus.value.current, 1);

      controller.findNext();
      expect(notifications, 2);
      expect(controller.searchStatus.value.current, 2);

      // Clearing search notifies once, repeating clearSearch does not re-notify.
      controller.clearSearch();
      expect(notifications, 3);
      controller.clearSearch();
      expect(notifications, 3);
    });
  });
}
