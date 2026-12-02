import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';

Widget _host(ThemeData theme, Widget body) => MaterialApp(
  theme: theme,
  localizationsDelegates: const [
    ...GlobalMaterialLocalizations.delegates,
    GlobalMuiLocalizations.delegate,
  ],
  home: Scaffold(body: body),
);

void main() {
  for (final (theme, group, modal, thickness) in [
    (buildMuiTheme(brightness: .light), 16.0, 24.0, 4.0),
    (
      buildMuiTheme(brightness: .light, radii: const MuiRadii(lg: 20)),
      20.0,
      30.0,
      4.0,
    ),
    (
      buildMuiTheme(brightness: .light, density: const MuiDensity.pointer()),
      8.0,
      12.0,
      8.0,
    ),
  ]) {
    final groupCorners = BorderRadius.circular(group);
    final modalCorners = BorderRadius.circular(modal);
    final sheetCorners = BorderRadius.vertical(top: Radius.circular(modal));
    testWidgets('Material and overlay shapes with group radius $group', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          theme,
          const Column(
            children: [
              Card(child: Text('card')),
              Dialog(child: Text('dialog')),
            ],
          ),
        ),
      );
      Material surface(String text) => tester.widget<Material>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Material))
            .first,
      );
      BorderRadiusGeometry corners(ShapeBorder? shape) =>
          (shape as RoundedRectangleBorder).borderRadius;
      expect(corners(surface('card').shape), groupCorners);
      expect(corners(surface('dialog').shape), modalCorners);
      expect(corners(theme.datePickerTheme.shape), modalCorners);
      expect(corners(theme.timePickerTheme.shape), modalCorners);
      expect(corners(theme.bottomSheetTheme.shape), sheetCorners);
      expect(theme.scrollbarTheme.thickness!.resolve({}), thickness);

      final page = tester.element(find.text('card'));
      unawaited(MAlert.show<void>(page, title: 'alert', actions: const []));
      await tester.pumpAndSettle();
      expect(surface('alert').borderRadius, modalCorners);
      Navigator.of(page).pop();
      await tester.pumpAndSettle();

      unawaited(MSheet.show<void>(page, builder: (_) => const Text('sheet')));
      await tester.pumpAndSettle();
      expect(corners(surface('sheet').shape), sheetCorners);
      Navigator.of(page).pop();
      await tester.pumpAndSettle();

      final dismiss = MSnackbar.show(
        page,
        message: 'message',
        duration: null,
        action: MSnackbarAction(label: 'undo', onPressed: () {}),
      );
      await tester.pumpAndSettle();
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('message'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(corners((box.decoration as ShapeDecoration).shape), groupCorners);
      final action = tester.widget<MInkWell>(
        find.ancestor(of: find.text('undo'), matching: find.byType(MInkWell)),
      );
      expect(action.borderRadius, BorderRadius.circular(group - 4));
      dismiss();
      await tester.pumpAndSettle();
    });

    testWidgets('setting rows clip only outside corners at $group', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          theme,
          const CustomScrollView(
            slivers: [
              MSliverSettingGroup(
                children: [
                  SettingListTile(title: 'first', isFirst: true),
                  SettingListTile(title: 'middle'),
                  SettingListTile(title: 'last', isLast: true),
                ],
              ),
            ],
          ),
        ),
      );
      Finder ancestor(String row, Type type) =>
          find.ancestor(of: find.text(row), matching: find.byType(type));
      final first = BorderRadius.vertical(top: Radius.circular(group));
      final last = BorderRadius.vertical(bottom: Radius.circular(group));
      expect(
        tester
            .widget<ClipRRect>(ancestor('first', ClipRRect).last)
            .borderRadius,
        first,
      );
      expect(
        tester.widget<ClipRRect>(ancestor('last', ClipRRect).last).borderRadius,
        last,
      );
      expect(
        tester.widget<MInkWell>(ancestor('first', MInkWell)).borderRadius,
        first,
      );
      expect(
        tester.widget<MInkWell>(ancestor('middle', MInkWell)).borderRadius,
        isNull,
      );
      expect(
        tester.widget<MInkWell>(ancestor('last', MInkWell)).borderRadius,
        last,
      );
    });
  }
}
