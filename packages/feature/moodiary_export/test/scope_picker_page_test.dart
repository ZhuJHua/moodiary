import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_export/src/data/export_scope.dart';
import 'package:moodiary_export/src/presentation/scope_picker_page.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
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
    MPageRoute(builder: (_) => ScopePickerPage(initial: initial)),
  );
  await tester.pumpAndSettle();
  return (result: result);
}

void _expectDisabled(WidgetTester tester) {
  final button = find.widgetWithText(MButton, l10n.export.nothingSelected);
  expect(tester.widget<MButton>(button).onPressed, isNull);
}

void main() {
  testWidgets(
    'date scope restores both ends, preserves cancellation and disables confirmation after clear',
    (tester) async {
      final from = DateTime(2024, 2, 29), to = DateTime(2024, 3, 1);
      await _open(tester, DateRangeScope(from, to));
      final subtitle = find.text(
        l10n.export.dateRangeValue(from: '2024/02/29', to: '2024/03/01'),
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
      await tester.tap(find.text('Clear range'));
      await tester.pumpAndSettle();
      _expectDisabled(tester);
    },
  );
  testWidgets('arrow keys change scope and a category row toggles once', (
    tester,
  ) async {
    final picker = await _open(tester, const AllDiariesScope());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    _expectDisabled(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text(l10n.export.tapToPick), findsOneWidget);
    _expectDisabled(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    final uncategorized = find.text(l10n.export.uncategorized);
    await tester.tap(uncategorized);
    await tester.pump();
    await tester.tap(uncategorized);
    await tester.pump();
    _expectDisabled(tester);
    await tester.tap(uncategorized);
    await tester.tap(find.text('Work'));
    await tester.pump();
    await tester.tap(find.text(l10n.export.confirm));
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
    await tester.tap(find.text(l10n.export.confirm));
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
