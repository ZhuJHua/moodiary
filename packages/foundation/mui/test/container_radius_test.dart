import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;
import 'package:mui/testing.dart';

Widget _host(MuiThemeData theme, Widget body) => MuiTestApp(
  theme: theme,
  home: MScaffold(body: body),
);

void main() {
  for (final (theme, group, modal) in [
    (buildMuiTheme(brightness: .light), 16.0, 24.0),
    (
      buildMuiTheme(brightness: .light, radii: const MuiRadii(lg: 20)),
      20.0,
      30.0,
    ),
    (
      buildMuiTheme(brightness: .light, density: const MuiDensity.pointer()),
      8.0,
      12.0,
    ),
  ]) {
    final groupCorners = BorderRadius.circular(group);
    final modalCorners = BorderRadius.circular(modal);
    // Touch opens MSheet as a bottom sheet (top corners only), pointer as a
    // centered dialog.
    final sheetCorners = theme.density.mode == MuiDensityMode.touch
        ? BorderRadius.vertical(top: Radius.circular(modal))
        : modalCorners;
    testWidgets('Surface and overlay shapes with group radius $group', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(theme, const MSurface(child: Text('surface'))),
      );
      final surface = find.descendant(
        of: find.byType(MSurface),
        matching: find.byType(ClipRSuperellipse),
      );
      expect(
        tester.widget<ClipRSuperellipse>(surface).borderRadius,
        groupCorners,
      );
      BorderRadiusGeometry corners(ShapeBorder shape) =>
          (shape as RoundedSuperellipseBorder).borderRadius;
      final page = tester.element(find.text('surface'));
      unawaited(MAlert.show<void>(page, title: 'alert', actions: const []));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ClipRSuperellipse>(
              find
                  .ancestor(
                    of: find.text('alert'),
                    matching: find.byType(ClipRSuperellipse),
                  )
                  .first,
            )
            .borderRadius,
        modalCorners,
      );
      Navigator.of(page).pop();
      await tester.pumpAndSettle();

      unawaited(MSheet.show<void>(page, builder: (_) => const Text('sheet')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ClipRSuperellipse>(
              find
                  .ancestor(
                    of: find.text('sheet'),
                    matching: find.byType(ClipRSuperellipse),
                  )
                  .first,
            )
            .borderRadius,
        sheetCorners,
      );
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

    testWidgets('setting group clips its rows at radius $group', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          theme,
          CustomScrollView(
            slivers: [
              MSliverSettingGroup(
                children: [
                  MListTile(title: 'first', isFirst: true, onTap: () {}),
                  MListTile(title: 'middle', onTap: () {}),
                  MListTile(title: 'last', isLast: true, onTap: () {}),
                ],
              ),
            ],
          ),
        ),
      );
      final pointer = theme.density.mode == MuiDensityMode.pointer;
      if (pointer) {
        expect(find.byType(MSliverClipRSuperellipse), findsNothing);
      } else {
        expect(
          tester
              .widget<MSliverClipRSuperellipse>(
                find.byType(MSliverClipRSuperellipse),
              )
              .borderRadius,
          groupCorners,
        );
      }
      final first = BorderRadius.vertical(top: Radius.circular(group));
      final last = BorderRadius.vertical(bottom: Radius.circular(group));
      for (final (title, corners) in [
        ('first', first),
        ('middle', null),
        ('last', last),
      ]) {
        final tile = find.widgetWithText(MListTile, title);
        final ink = find.descendant(of: tile, matching: find.byType(MInkWell));
        final inkCorners = pointer ? groupCorners : corners;
        expect(tester.widget<MInkWell>(ink).borderRadius, inkCorners);
        final inkClip = find.descendant(
          of: ink,
          matching: find.byType(ClipRSuperellipse),
        );
        if (inkCorners == null) {
          expect(inkClip, findsNothing);
        } else {
          expect(
            tester.widget<ClipRSuperellipse>(inkClip).borderRadius,
            inkCorners,
          );
        }
        if (pointer) {
          expect(tester.getRect(ink), tester.getRect(tile));
        }
      }
    });
  }
}
