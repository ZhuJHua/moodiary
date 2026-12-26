import 'dart:async' show unawaited;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_desktop/app/window/window_bar.dart';
import 'package:moodiary_router/moodiary_router.dart';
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

  testWidgets(
    'WindowFrame isolates route semantics and keeps bar AXTree clean on Windows',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);

      final semantics = tester.ensureSemantics();
      final router = GoRouter(
        routes: [
          moodiaryRoute(
            path: '/',
            builder: (_, _) => const Center(child: Text('Route body')),
          ),
        ],
      );
      addTearDown(router.dispose);

      try {
        await tester.pumpWidget(
          MuiApp.router(
            theme: buildMuiTheme(
              brightness: .light,
              density: const MuiDensity.pointer(),
              platform: TargetPlatform.windows,
            ),
            routerConfig: router,
            builder: (_, child) => Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) => WindowFrame(
                  leadingMenu: Builder(
                    builder: (menuContext) => MIconButton(
                      size: .sm,
                      icon: const Icon(LucideIcons.menu, size: 16),
                      tooltip: 'App menu',
                      onPressed: () => unawaited(
                        MMenu.show<String>(
                          menuContext,
                          entries: const [
                            MMenuEntry(value: 'new', label: 'New'),
                          ],
                        ),
                      ),
                    ),
                  ),
                  leadingAction: MIconButton(
                    size: .sm,
                    icon: const Icon(LucideIcons.panelLeft, size: 16),
                    tooltip: 'Sidebar',
                    onPressed: () {},
                  ),
                  center: const SizedBox(
                    width: 280,
                    child: MField(hintText: 'Search'),
                  ),
                  actions: [
                    MIconButton(
                      icon: const Icon(LucideIcons.panelRight),
                      tooltip: 'Details',
                      onPressed: () {},
                    ),
                  ],
                  child: child!,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final exposed = {
          for (final n in binding.axTree.liveNodes.values) ...[
            if (n.tooltip.isNotEmpty) n.tooltip,
            if (n.label.isNotEmpty) n.label,
          ],
        };
        expect(
          exposed,
          containsAll(['App menu', 'Sidebar', 'Details']),
          reason: 'Route ModalBarrier must not block window bar from AXTree',
        );

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        for (final icon in [
          LucideIcons.menu,
          LucideIcons.panelLeft,
          LucideIcons.panelRight,
        ]) {
          await mouse.moveTo(tester.getCenter(find.byIcon(icon)));
          await tester.pump(const Duration(milliseconds: 600));
        }
        await mouse.moveTo(Offset.zero);
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(LucideIcons.menu));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        await tester.tap(find.byType(MField));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(1024, 720);
        await tester.pumpAndSettle();

        expect(binding.axTree.batchCount, greaterThan(0));
        expect(binding.axTree.violations, isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      } finally {
        semantics.dispose();
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
