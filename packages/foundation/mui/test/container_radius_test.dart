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

      // The bottom-sheet form (top corners only) is the compact layout; wider
      // windows open MSheet as a centered dialog.
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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

    testWidgets('setting group and row clipping at radius $group', (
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
      final first = BorderRadius.vertical(top: Radius.circular(group));
      final last = BorderRadius.vertical(bottom: Radius.circular(group));
      for (final (title, corners) in [
        ('first', first),
        ('middle', null),
        ('last', last),
      ]) {
        final tile = find.widgetWithText(SettingListTile, title);
        final row = tester.widget(tile);
        final groupClip = find.byWidgetPredicate(
          (widget) => widget is ClipRRect && identical(widget.child, row),
        );
        if (corners == null) {
          expect(groupClip, findsNothing);
        } else {
          expect(tester.widget<ClipRRect>(groupClip).borderRadius, corners);
        }
        final ink = find.descendant(of: tile, matching: find.byType(MInkWell));
        final pointer =
            theme.extension<MuiTokens>()!.density.mode == MuiInputMode.pointer;
        // Pointer rows are inset 4 px on every side, so all four inner corners shrink by 4.
        final inkCorners = pointer ? BorderRadius.circular(group - 4) : corners;
        expect(tester.widget<MInkWell>(ink).borderRadius, inkCorners);
        final inkClip = find.descendant(
          of: ink,
          matching: find.byType(ClipRRect),
        );
        if (inkCorners == null) {
          expect(inkClip, findsNothing);
        } else {
          expect(tester.widget<ClipRRect>(inkClip).borderRadius, inkCorners);
        }
        if (pointer) {
          expect(tester.getRect(ink), tester.getRect(tile).deflate(4));
        }
      }
    });
  }
}
