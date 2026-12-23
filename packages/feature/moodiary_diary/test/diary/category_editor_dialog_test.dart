import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../support/pump.dart';

void main() {
  testWidgets('editor returns entered name and picked color', (t) async {
    CategoryDraft? result;
    await t.pumpWidget(
      muiTestApp(
        wrapScaffold: false,
        Builder(
          builder: (context) => MScaffold(
            body: Center(
              child: MButton(
                onPressed: () async {
                  result = await showCategoryEditor(
                    context,
                    initialName: '',
                    initialColor: null,
                  );
                },
                label: 'open',
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final field = find.byType(MField);
    final error = find.text(t.element(field).l10n.diary.categoryNameEmpty);
    final save = find.text(l10n.common.save);
    expect(
      t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(error, findsNothing);
    await t.tap(save);
    await t.pump();
    expect(error, findsOneWidget);
    await t.enterText(field, '   ');
    await t.tap(save);
    await t.pump();
    expect(error, findsOneWidget);
    expect(result, isNull);
    await t.enterText(field, '  travel  ');
    await t.pump();
    expect(error, findsNothing);
    await t.tap(
      find
          .descendant(
            of: find.byType(MSwatchGrid),
            matching: find.byType(MInkWell),
          )
          .at(2),
    );
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(result?.name, 'travel');
    expect(result?.color, kCategoryPalette[2].toARGB32());
  });
}
