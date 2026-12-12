import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets('toast without a mounted host is a no-op', (tester) async {
    expect(() => toast.info(message: 'Hello'), returnsNormally);
    final task = toast.block();
    await task.done();
    await task.done();
  });

  testWidgets('task handles stay with their window', (tester) async {
    final first = GlobalKey<NavigatorState>();
    final second = GlobalKey<NavigatorState>();
    Widget window(GlobalKey<NavigatorState> key) => Expanded(
      child: MuiTestApp(
        navigatorKey: key,
        navigatorObservers: [MBlockingTaskObserver()],
        builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    final firstWindow = window(first);
    Widget windows({required bool both}) => Row(
      textDirection: TextDirection.ltr,
      children: [firstWindow, if (both) window(second)],
    );

    await tester.pumpWidget(windows(both: false));
    toast.info(message: 'First notice');
    await tester.pumpWidget(windows(both: true));
    final firstTask = MBlockingTask.run(
      first.currentState!.overlay!.context,
      label: 'First task',
    );
    toast.info(message: 'Second notice');
    final secondTask = toast.block(message: 'Second task');
    await tester.pump();
    expect(find.text('First notice'), findsNothing);
    expect(find.text('Second notice'), findsNothing);

    expect(find.text('First task'), findsOneWidget);
    expect(find.text('Second task'), findsOneWidget);
    final firstDone = firstTask.done();
    await tester.pump();
    await firstDone;
    expect(find.text('First notice'), findsOneWidget);
    expect(find.text('Second notice'), findsNothing);
    final secondDone = secondTask.done();
    await tester.pump();
    await secondDone;
    expect(find.text('Second notice'), findsOneWidget);

    MSnackbar.show(
      second.currentState!.overlay!.context,
      message: 'Undoable',
      action: MSnackbarAction(label: 'Undo', onPressed: () {}),
    );
    await tester.pump();
    expect(find.text('Undo'), findsOneWidget);
    MSnackbar.dismiss(second.currentState!.overlay!.context);
    await tester.pump();
    expect(find.text('Undo'), findsNothing);
    expect(find.text('First notice'), findsOneWidget);
  });

  testWidgets('a new toast replaces the current one', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    toast.info(message: 'Old');
    toast.error(message: 'New');
    await tester.pump();
    expect(find.text('Old'), findsNothing);
    expect(find.byIcon(LucideIcons.x), findsNothing);
    final notice = find.text('New');
    final theme = tester.element(notice).theme;
    final colors = theme.colors;
    expect(tester.widget<Text>(notice).style!.color, colors.text);
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.circleAlert)).color,
      colors.danger.text,
    );
    final panel = tester.widget<DecoratedBox>(
      find.ancestor(of: notice, matching: find.byType(DecoratedBox)).first,
    );
    final decoration = panel.decoration as ShapeDecoration;
    expect(decoration.color, colors.raised);
    expect(decoration.shadows, theme.elevations.high);
    expect(
      decoration.shape,
      StadiumBorder(
        side: BorderSide(color: colors.divider, width: theme.borders.hairline),
      ),
    );
  });

  testWidgets('toast variants use unified raised surface and semantic icons', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    final theme = tester.element(find.byType(MScaffold)).theme;
    final colors = theme.colors;

    void expectToast({
      required String text,
      required IconData icon,
      required Color iconColor,
    }) {
      expect(find.byIcon(LucideIcons.x), findsNothing);
      final notice = find.text(text);
      expect(notice, findsOneWidget);
      expect(tester.widget<Text>(notice).style!.color, colors.text);
      final iconWidget = tester.widget<Icon>(find.byIcon(icon));
      expect(iconWidget.size, 16);
      expect(iconWidget.color, iconColor);
      final panel = tester.widget<DecoratedBox>(
        find.ancestor(of: notice, matching: find.byType(DecoratedBox)).first,
      );
      final decoration = panel.decoration as ShapeDecoration;
      expect(decoration.color, colors.raised);
      expect(
        decoration.shape,
        StadiumBorder(
          side: BorderSide(
            color: colors.divider,
            width: theme.borders.hairline,
          ),
        ),
      );
    }

    toast.info(message: 'Copied');
    await tester.pump();
    expectToast(
      text: 'Copied',
      icon: LucideIcons.info,
      iconColor: colors.textMuted,
    );

    toast.success(message: 'Saved');
    await tester.pump();
    expectToast(
      text: 'Saved',
      icon: LucideIcons.circleCheck,
      iconColor: colors.success.text,
    );

    toast.error(message: 'Failed');
    await tester.pump();
    expectToast(
      text: 'Failed',
      icon: LucideIcons.circleAlert,
      iconColor: colors.danger.text,
    );
  });

  testWidgets(
    'compact mobile places toast at top-center without colliding with snackbar',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      tester.view.viewPadding = const FakeViewPadding(top: 44);
      addTearDown(tester.view.reset);

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigatorKey,
          builder: (_, child) => MToastHost(
            navigatorKey: navigatorKey,
            bottomInset: 56,
            child: child!,
          ),
          home: const MScaffold(body: SizedBox.expand()),
        ),
      );
      final context = tester.element(find.byType(MScaffold));

      MSnackbar.show(
        context,
        message: 'Deleted entry',
        duration: null,
        action: MSnackbarAction(label: 'Undo', onPressed: () {}),
      );
      toast.success(message: 'Synced');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Deleted entry'), findsOneWidget);
      expect(find.text('Synced'), findsOneWidget);

      final toastBox = find
          .ancestor(
            of: find.text('Synced'),
            matching: find.byType(DecoratedBox),
          )
          .first;
      final snackbarBox = find
          .ancestor(
            of: find.text('Deleted entry'),
            matching: find.byType(DecoratedBox),
          )
          .first;

      final toastRect = tester.getRect(toastBox);
      final snackbarRect = tester.getRect(snackbarBox);

      expect(toastRect.top, closeTo(52, 0.5));
      expect(toastRect.center.dx, closeTo(200, 0.5));
      expect(toastRect.bottom, lessThan(snackbarRect.top));
      expect(snackbarRect.bottom, closeTo(800 - 56 - 12, 0.5));
    },
  );

  testWidgets(
    'desktop places toast and snackbar at bottom-right and stacks them cleanly',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigatorKey,
          builder: (_, child) =>
              MToastHost(navigatorKey: navigatorKey, child: child!),
          home: const MScaffold(body: SizedBox.expand()),
        ),
      );
      final context = tester.element(find.byType(MScaffold));

      toast.info(message: 'Copied link');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final toastBox = find
          .ancestor(
            of: find.text('Copied link'),
            matching: find.byType(DecoratedBox),
          )
          .first;
      expect(tester.getBottomRight(toastBox), const Offset(1176, 776));

      MSnackbar.show(
        context,
        message: 'Entry archived',
        duration: null,
        action: MSnackbarAction(label: 'Undo', onPressed: () {}),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final snackbarBox = find
          .ancestor(
            of: find.text('Entry archived'),
            matching: find.byType(DecoratedBox),
          )
          .first;
      final toastRect = tester.getRect(toastBox);
      final snackbarRect = tester.getRect(snackbarBox);

      expect(snackbarRect.bottomRight, const Offset(1176, 776));
      expect(toastRect.right, closeTo(1176, 0.5));
      expect(snackbarRect.top - toastRect.bottom, closeTo(8, 0.5));
    },
  );

  testWidgets(
    'toast auto-dismisses, pauses on hold/hover, and dismisses on tap or swipe',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);

      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigatorKey,
          builder: (_, child) =>
              MToastHost(navigatorKey: navigatorKey, child: child!),
          home: const MScaffold(body: SizedBox.expand()),
        ),
      );

      // Auto-dismisses after 3s.
      toast.info(message: 'Auto');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('Auto'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Auto'), findsNothing);

      // Tap dismisses immediately.
      toast.info(message: 'Tap me');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Tap me'));
      await tester.pumpAndSettle();
      expect(find.text('Tap me'), findsNothing);

      // Pointer hold pauses countdown and resumes on release.
      toast.info(message: 'Hold me');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Hold me')),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Hold me'), findsOneWidget);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Hold me'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Hold me'), findsNothing);

      // Mouse hover pauses countdown and resumes on exit.
      toast.info(message: 'Hover me');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Hover me')));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Hover me'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await mouse.removePointer();
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Hover me'), findsNothing);

      // Swipe up dismisses at top on compact mobile.
      toast.info(message: 'Swipe up');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.text('Swipe up'), const Offset(0, -40));
      await tester.pumpAndSettle();
      expect(find.text('Swipe up'), findsNothing);

      // Swipe down dismisses at bottom-right on desktop.
      tester.view.physicalSize = const Size(1200, 800);
      await tester.pump();
      toast.info(message: 'Swipe down');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.text('Swipe down'), const Offset(0, 40));
      await tester.pumpAndSettle();
      expect(find.text('Swipe down'), findsNothing);
    },
  );

  testWidgets(
    'toast animates scale from 0.96 to 1.0 and honors disableAnimations',
    (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      Widget host({required bool disableAnimations}) => MuiTestApp(
        navigatorKey: navigatorKey,
        disableAnimations: disableAnimations,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      );

      await tester.pumpWidget(host(disableAnimations: false));
      toast.info(message: 'Animated');
      await tester.pump();
      Transform scaleTransform(String text) => tester.widget<Transform>(
        find
            .ancestor(of: find.text(text), matching: find.byType(Transform))
            .first,
      );
      expect(
        scaleTransform('Animated').transform.storage[0],
        closeTo(0.96, 1e-4),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        scaleTransform('Animated').transform.storage[0],
        closeTo(1.0, 1e-4),
      );

      await tester.pumpWidget(host(disableAnimations: true));
      toast.info(message: 'Instant');
      await tester.pump();
      expect(
        scaleTransform('Instant').transform.storage[0],
        closeTo(1.0, 1e-4),
      );
    },
  );

  testWidgets('unhosted toast and snackbar do not clobber each other', (
    tester,
  ) async {
    late BuildContext page;
    await tester.pumpWidget(
      MuiTestApp(
        disableAnimations: true,
        home: Builder(
          builder: (context) {
            page = context;
            return const MScaffold(body: SizedBox.expand());
          },
        ),
      ),
    );
    final dismiss = MSnackbar.show(
      page,
      message: 'Unhosted snackbar',
      duration: null,
    );
    // ignore: invalid_use_of_internal_member
    MSnackbar.showToast(
      page,
      message: 'Unhosted toast',
      icon: LucideIcons.info,
    );
    await tester.pump();

    expect(find.text('Unhosted snackbar'), findsOneWidget);
    expect(find.text('Unhosted toast'), findsOneWidget);

    await tester.tap(find.text('Unhosted toast'));
    await tester.pump();
    expect(find.text('Unhosted toast'), findsNothing);
    expect(find.text('Unhosted snackbar'), findsOneWidget);

    dismiss();
    await tester.pump();
    expect(find.text('Unhosted snackbar'), findsNothing);
  });
}
