import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/src/data/export_scope.dart';
import 'package:moodiary_export/src/presentation/scope/mobile_scope_picker_page.dart';
import 'package:moodiary_export/src/presentation/scope/scope_picker_controller.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Categories extends Fake implements CategoryRepository {
  @override
  Future<List<Category>> getAllCategories() async => [
    Category.create(categoryName: 'Work').copyWith(id: 'work'),
  ];
}

class _Diaries extends Fake implements DiaryRepository {
  _Diaries(this.diaries);
  final List<Diary> diaries;

  @override
  Future<List<Diary>> getAllDiaries() async => diaries;
}

Future<({Future<ExportScope?> result})> _open(
  WidgetTester tester,
  ExportScope initial, {
  bool empty = false,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  final diary = Diary.empty(type: .tiptap)
      .copyWith(time: DateTime(2024, 2, 29, 20).toUtc());
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        categoryRepositoryProvider.overrideWithValue(_Categories()),
        diaryRepositoryProvider.overrideWithValue(
          _Diaries([
            if (!empty) ...[
              diary.copyWith(id: 'one', contentText: 'First entry'),
              diary.copyWith(
                id: 'two',
                categoryId: 'work',
                contentText: 'Second entry',
              ),
              diary.copyWith(id: 'hidden', show: false),
            ],
          ]),
        ),
      ],
      child: TranslationProvider(
        child: MuiTestApp(
          navigatorKey: navigator,
          home: const SizedBox.shrink(),
        ),
      ),
    ),
  );
  final result = navigator.currentState!.push<ExportScope>(
    MPageRoute(builder: (_) => MobileScopePickerPage(initial: initial)),
  );
  await tester.pumpAndSettle();
  return (result: result);
}

void _expectDisabled(WidgetTester tester) {
  final button = find.widgetWithText(MButton, l10n.export.nothingSelected);
  expect(tester.widget<MButton>(button).onPressed, isNull);
}

void main() {
  test('category totals include orphaned diaries as uncategorized and omit hidden entries', () async {
    final controller = ScopePickerController(
      const CategoryScope({'work', 'deleted', null}, ''),
    );
    addTearDown(controller.dispose);
    final diary = Diary.empty(type: .tiptap);
    await controller.load(
      _Categories(),
      _Diaries([
        diary.copyWith(id: '1', categoryId: 'work'),
        diary.copyWith(id: '2', categoryId: 'deleted'),
        diary.copyWith(id: '3', categoryId: 'work', show: false),
      ]),
      includeEmpty: true,
    );
    expect(controller.categoryCounts, {'work': 1, null: 1});
    expect(controller.categoryIds, {'work', null});
    expect(controller.count(controller.selection(l10n)), 2);
    controller.checkCategory(null, false);
    expect(controller.count(controller.selection(l10n)), 1);
  });

  testWidgets(
    'date scope restores both ends, preserves cancellation and disables confirmation after clear',
    (tester) async {
      final from = DateTime(2024, 2, 29), to = DateTime(2024, 3, 1);
      await _open(tester, DateRangeScope(from, to));
      final subtitle = find.text(
        l10n.export.dateRangeValue(
          from: TimeFormat.longDate(from),
          to: TimeFormat.longDate(to),
        ),
      );
      Future<void> open() async {
        await tester.tap(subtitle);
        await tester.pumpAndSettle();
      }

      await open();
      bool canConfirm() =>
          tester.getSemantics(find.text('OK')).flagsCollection.isEnabled ==
          .isTrue;
      expect(canConfirm(), isTrue);
      expect(
        tester.getSemantics(find.text('28')).flagsCollection.isEnabled.name,
        'isFalse',
      );
      await tester.tap(find.text('29'));
      await tester.pump();
      expect(canConfirm(), isFalse);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await open();
      expect(canConfirm(), isTrue);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      _expectDisabled(tester);
    },
  );
  testWidgets('category scope toggles rows and confirms selection', (
    tester,
  ) async {
    final picker = await _open(tester, const AllDiariesScope());
    await tester.tap(find.text(l10n.export.scopeByCategory));
    await tester.pumpAndSettle();
    _expectDisabled(tester);
    final uncategorized = find.text(l10n.export.uncategorized);
    await tester.tap(uncategorized);
    await tester.pump();
    await tester.tap(uncategorized);
    await tester.pump();
    _expectDisabled(tester);
    await tester.tap(uncategorized);
    await tester.tap(find.text('Work'));
    await tester.pump();
    await tester.tap(find.text(l10n.common.ok));
    expect((await picker.result as CategoryScope).categoryIds, {null, 'work'});
  });

  testWidgets('picked rows and select all return only visible diary IDs', (
    tester,
  ) async {
    final picker = await _open(
      tester,
      const PickedScope({'missing', 'hidden'}),
    );
    _expectDisabled(tester);
    final selectAll = find.text(l10n.export.selectAll);
    await tester.tap(find.text('First entry'));
    await tester.pump();
    await tester.tap(selectAll);
    await tester.pump();
    await tester.tap(selectAll);
    await tester.pump();
    _expectDisabled(tester);
    await tester.tap(selectAll);
    await tester.pump();
    await tester.tap(find.text('First entry'));
    await tester.pump();
    await tester.tap(find.text(l10n.common.ok));
    expect((await picker.result as PickedScope).diaryIds, {'two'});
  });

  testWidgets('empty diary list disables select all and confirmation', (
    tester,
  ) async {
    await _open(tester, const PickedScope({}), empty: true);
    final row = find.widgetWithText(MListTile, l10n.export.selectAll);
    expect(tester.widget<MListTile>(row).onChanged, isNull);
    _expectDisabled(tester);
  });

  testWidgets('cancel discards edits to the restored category selection', (
    tester,
  ) async {
    const initial = CategoryScope({null}, '');
    final picker = await _open(tester, initial);
    await tester.tap(find.text(l10n.export.uncategorized));
    await tester.pump();
    _expectDisabled(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(await picker.result, isNull);
    expect(initial.categoryIds, {null});
  });
}
