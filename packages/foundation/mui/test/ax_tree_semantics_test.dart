import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _AxTreeTestBinding extends AutomatedTestWidgetsFlutterBinding {
  final axTree = AxTreeVerifier();

  static _AxTreeTestBinding ensureInitialized() =>
      _instance ??= _AxTreeTestBinding();

  static _AxTreeTestBinding? _instance;

  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() =>
      axTree.wrap(super.createSemanticsUpdateBuilder());
}

void main() {
  final binding = _AxTreeTestBinding.ensureInitialized();

  setUp(() => binding.axTree.reset());

  group('AXTree semantics integrity', () {
    testWidgets(
      'focusing MIconButton inside MTooltip and resizing leaves zero orphans',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);

        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MScaffold(
                body: Row(
                  children: [
                    MIconButton(
                      tooltip: 'Search',
                      icon: const Icon(LucideIcons.search),
                      onPressed: () {},
                    ),
                    MIconButton(
                      tooltip: 'Settings',
                      icon: const Icon(LucideIcons.settings),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(find.byType(CompositedTransformFollower), findsOneWidget);

          tester.view.physicalSize = const Size(640, 480);
          await tester.pumpAndSettle();

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(find.byType(CompositedTransformFollower), findsOneWidget);

          tester.view.physicalSize = const Size(960, 720);
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'hovering sibling disabled MTooltips preserves separate anchors',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MScaffold(
                body: Center(
                  child: Semantics(
                    container: true,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MTooltip(
                          message: 'Undo',
                          child: MInkWell(
                            enabled: false,
                            child: SizedBox.square(
                              dimension: 32,
                              child: Icon(LucideIcons.undo2, size: 16),
                            ),
                          ),
                        ),
                        MTooltip(
                          message: 'Redo',
                          child: MInkWell(
                            enabled: false,
                            child: SizedBox.square(
                              dimension: 32,
                              child: Icon(LucideIcons.redo2, size: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);

          await mouse.moveTo(tester.getCenter(find.byIcon(LucideIcons.undo2)));
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.text('Undo', findRichText: true), findsOneWidget);

          await mouse.moveTo(tester.getCenter(find.byIcon(LucideIcons.redo2)));
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.text('Redo', findRichText: true), findsOneWidget);

          await mouse.moveTo(Offset.zero);
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'MAttachedPopover wrapping MTooltip opens tooltip and popover cleanly',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final popover = OverlayPortalController();

          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MScaffold(
                body: Center(
                  child: MAttachedPopover(
                    controller: popover,
                    width: 220,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Context details'),
                    ),
                    child: MTooltip(
                      message: 'Context window',
                      child: MInkWell(
                        onTap: popover.toggle,
                        child: const SizedBox.square(
                          dimension: 32,
                          child: Icon(LucideIcons.gauge, size: 16),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);

          final icon = find.byIcon(LucideIcons.gauge);
          await mouse.moveTo(tester.getCenter(icon));
          await tester.pump(const Duration(milliseconds: 600));
          expect(
            find.text('Context window', findRichText: true),
            findsOneWidget,
          );

          await tester.tap(icon);
          await tester.pumpAndSettle();
          expect(find.text('Context details'), findsOneWidget);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          await mouse.moveTo(Offset.zero);
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'MLineChart tooltip inspection keeps anchor in semantics tree',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MScaffold(
                body: Center(
                  child: SizedBox(
                    width: 300,
                    child: MLineChart(
                      values: const [1, null, 3],
                      yMin: 0,
                      yMax: 4,
                      pointColor: (_, _) => MColors.black,
                      tooltipBuilder: (i, v) => Text('point $i: $v'),
                      onPointSelected: (_) {},
                      semanticsLabel: 'Trend',
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          final start = tester.getTopLeft(find.byType(MLineChart));
          await mouse.addPointer(location: start + const Offset(17, 144));
          await tester.pumpAndSettle();
          expect(find.text('point 0: 1.0'), findsOneWidget);

          await mouse.moveTo(start + const Offset(290, 60));
          await tester.pumpAndSettle();
          expect(find.text('point 2: 3.0'), findsOneWidget);

          await mouse.moveTo(Offset.zero);
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'MSnackbarHost showing toast and snackbar with focused actions leaves zero orphans',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MSnackbarHost(
                child: MScaffold(
                  body: Center(
                    child: MIconButton(
                      tooltip: 'Delete',
                      icon: const Icon(LucideIcons.trash2),
                      onPressed: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final context = tester.element(find.byType(MScaffold));
          MSnackbar.show(
            context,
            message: 'Deleted',
            duration: null,
            action: MSnackbarAction(label: 'Undo', onPressed: () {}),
          );
          await tester.pumpAndSettle();
          expect(find.text('Deleted'), findsOneWidget);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();

          MSnackbar.dismiss(context);
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'focusing MInkWell inside ExcludeSemantics and unmounting before post-frame is safe',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MuiTestApp(
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
              home: MScaffold(
                body: Semantics(
                  button: true,
                  label: 'Close',
                  excludeSemantics: true,
                  onTap: () {},
                  child: MInkWell(
                    semanticButton: false,
                    onTap: () {},
                    child: const SizedBox.square(dimension: 32),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(find.byType(CompositedTransformFollower), findsOneWidget);

          // Unmount immediately while a focus ring is mounted.
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();

          expect(binding.axTree.batchCount, greaterThan(0));
          expect(binding.axTree.violations, isEmpty);
        } finally {
          semantics.dispose();
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  });
}
