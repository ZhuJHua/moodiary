import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

void main() {
  late BuildContext page;

  Widget app({Widget? home, MuiDensity density = const MuiDensity.touch()}) =>
      MuiTestApp(
        density: density,
        locale: const Locale('zh'),
        home:
            home ??
            Builder(
              builder: (context) {
                page = context;
                return const MScaffold(body: SizedBox.expand());
              },
            ),
      );

  Future<void> pump(
    WidgetTester tester, {
    Widget? home,
    MuiDensity density = const MuiDensity.touch(),
  }) => tester.pumpWidget(app(home: home, density: density));

  final ring = find.byKey(const Key('snackbar countdown ring'));

  const action = MSnackbarAction(label: 'Undo', onPressed: _noop);

  for (final hosted in [false, true]) {
    testWidgets('snackbar inherits caller theme (hosted=$hosted)', (
      tester,
    ) async {
      final dark = buildMuiTheme(brightness: .dark);
      final trigger = MuiTheme(data: dark, child: const Text('trigger'));
      await tester.pumpWidget(
        MuiTestApp(home: hosted ? MSnackbarHost(child: trigger) : trigger),
      );
      final close = MSnackbar.show(
        tester.element(find.text('trigger')),
        message: 'notice',
        duration: null,
      );
      await tester.pumpAndSettle();
      final notice = tester.element(find.text('notice'));
      expect(notice.theme.brightness, dark.brightness);
      final panel = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.text('notice'),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = panel.decoration as ShapeDecoration;
      expect(decoration.color, dark.colors.raised);
      expect(decoration.shadows, dark.elevations.high);
      expect(
        (decoration.shape as RoundedSuperellipseBorder).side,
        BorderSide(color: dark.colors.divider, width: dark.borders.hairline),
      );
      expect(
        tester.widget<Text>(find.text('notice')).style!.color,
        dark.colors.text,
      );
      close();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('toast shows independently alongside an active undo snackbar', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(
        theme: _mui,
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: const MScaffold(body: SizedBox.expand()),
      ),
    );
    final context = tester.element(find.byType(MScaffold));
    MSnackbar.show(context, message: 'Previous', action: action);
    var undone = false;
    MSnackbar.show(
      context,
      message: 'Merged',
      action: MSnackbarAction(label: 'Undo', onPressed: () => undone = true),
    );
    toast.success(message: 'Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Previous'), findsNothing);
    expect(find.text('Merged'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(undone, isTrue);
    expect(find.text('Merged'), findsNothing);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('action button uses subtle G2 surface with concentric radius', (
    tester,
  ) async {
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
    );
    final context = tester.element(find.byType(MScaffold));
    final theme = context.theme;
    final colors = theme.colors;
    MSnackbar.show(context, message: 'Deleted', duration: null, action: action);
    await tester.pumpAndSettle();

    final actionWell = tester.widget<MInkWell>(
      find.ancestor(of: find.text('Undo'), matching: find.byType(MInkWell)),
    );
    expect(actionWell.backgroundColor, colors.fill);
    expect(actionWell.hoverColor, colors.fillHover);
    expect(actionWell.pressedColor, colors.fillPressed);
    expect(
      actionWell.borderRadius,
      MuiRadius.inside(theme.containerBorderRadius(.group), 4),
    );
    expect(
      tester.widget<Text>(find.text('Undo')).style,
      theme.typography.labelLarge.emphasized.text,
    );
  });

  testWidgets(
    'queued messages survive action replacement and expire in order',
    (tester) async {
      await pump(
        tester,
        home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
      );
      final context = tester.element(find.byType(MScaffold));
      final stale = MSnackbar.show(
        context,
        message: 'Old action',
        action: action,
      );
      MSnackbar.show(context, message: 'First', duration: null);
      final cancel = MSnackbar.show(
        context,
        message: 'Cancelled',
        duration: null,
      );
      MSnackbar.show(context, message: 'Second', duration: null);
      MSnackbar.show(
        context,
        message: 'Replacement',
        action: action,
        duration: const Duration(milliseconds: 500),
      );
      stale();
      cancel();
      await tester.pump();
      expect(find.text('Replacement'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('First'), findsOneWidget);
      MSnackbar.dismiss(context);
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
    },
  );

  testWidgets('disposing the caller dismisses its hosted snackbar', (
    tester,
  ) async {
    late VoidCallback dismiss;
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await pump(
      tester,
      home: MSnackbarHost(
        child: ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, show, _) =>
              show ? _OnDispose(onDispose: () => dismiss()) : const SizedBox(),
        ),
      ),
    );
    dismiss = MSnackbar.show(
      tester.element(find.byType(_OnDispose)),
      message: 'Editor',
      duration: null,
    );
    await tester.pumpAndSettle();
    expect(find.text('Editor'), findsOneWidget);
    visible.value = false;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Editor'), findsNothing);
    expect(find.byType(MSnackbarHost), findsOneWidget);
  });

  testWidgets('touch can close a persistent snackbar at pointer density', (
    tester,
  ) async {
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
      density: const MuiDensity.pointer(),
    );
    MSnackbar.show(
      tester.element(find.byType(MScaffold)),
      message: 'Persistent',
      duration: null,
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.x), findsNothing);
    await tester.tapAt(const Offset(12, 12));
    await tester.pump();
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(find.text('Persistent'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('the ring shows only for a timed snackbar with an action', (
    tester,
  ) async {
    await pump(tester);
    MSnackbar.show(page, message: 'timed', action: action);
    await tester.pump();
    expect(ring, findsOneWidget);

    MSnackbar.show(page, message: 'plain');
    await tester.pump();
    expect(find.text('timed'), findsNothing);
    expect(ring, findsNothing);

    final dismiss = MSnackbar.show(
      page,
      message: 'sticky',
      action: action,
      duration: null,
    );
    await tester.pump();
    expect(ring, findsNothing);
    dismiss();
    await tester.pumpAndSettle();
    expect(find.text('sticky'), findsNothing);
  });

  testWidgets('it closes by itself, and not while it is held', (tester) async {
    await pump(tester);
    MSnackbar.show(
      page,
      message: 'timed',
      duration: const Duration(seconds: 1),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('timed'), findsNothing);

    MSnackbar.show(page, message: 'held', duration: const Duration(seconds: 1));
    await tester.pump();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('held')),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('held'), findsOneWidget);
    await finger.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('held'), findsNothing);
  });

  testWidgets('the action runs once and close leaves it alone', (tester) async {
    await pump(tester);
    var runs = 0;
    MSnackbar.show(
      page,
      message: 'first',
      action: MSnackbarAction(label: 'Undo', onPressed: () => runs++),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(runs, 1);
    expect(find.text('first'), findsNothing);

    MSnackbar.show(
      page,
      message: 'second',
      action: MSnackbarAction(label: 'Undo', onPressed: () => runs++),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(runs, 1);
    expect(find.text('second'), findsNothing);
  });

  testWidgets('wide windows keep it to a readable width', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    MSnackbar.show(page, message: 'wide', duration: null, bottom: 40);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final bar = find.ancestor(
      of: find.text('wide'),
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(bar.first).width, 420);
    expect(tester.getBottomLeft(bar.first), const Offset(590, 860));
  });

  testWidgets(
    'unhosted handles remove entries dismissed or replaced before the first frame',
    (tester) async {
      await pump(tester);
      final first = MSnackbar.show(page, message: 'first', duration: null);
      first();
      await tester.pumpAndSettle();
      expect(find.text('first'), findsNothing);
      // Repeated dismiss after pre-first-frame removal is a safe no-op.
      first();

      final replaced = MSnackbar.show(
        page,
        message: 'replaced',
        duration: null,
      );
      final active = MSnackbar.show(page, message: 'active', duration: null);
      await tester.pumpAndSettle();
      expect(find.text('replaced'), findsNothing);
      expect(find.text('active'), findsOneWidget);
      replaced();
      await tester.pumpAndSettle();
      expect(find.text('active'), findsOneWidget);
      active();
      await tester.pumpAndSettle();
      expect(find.text('active'), findsNothing);
    },
  );

  testWidgets('without hosts one snackbar is shared across root overlays', (
    tester,
  ) async {
    const left = Key('left');
    const right = Key('right');
    await tester.pumpWidget(
      Row(
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            child: app(
              home: const MScaffold(body: SizedBox.expand(), key: left),
            ),
          ),
          Expanded(
            child: app(
              home: const MScaffold(body: SizedBox.expand(), key: right),
            ),
          ),
        ],
      ),
    );
    final first = tester.element(find.byKey(left));
    final second = tester.element(find.byKey(right));
    expect(
      Overlay.of(first, rootOverlay: true),
      isNot(same(Overlay.of(second, rootOverlay: true))),
    );
    final stale = MSnackbar.show(first, message: 'first', duration: null);
    await tester.pumpAndSettle();
    final dismiss = MSnackbar.show(second, message: 'second', duration: null);
    stale();
    await tester.pumpAndSettle();
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
    dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets('hosts replace independently before the first frame', (
    tester,
  ) async {
    const left = Key('left');
    const right = Key('right');
    await pump(
      tester,
      home: const Row(
        children: [
          Expanded(
            child: MSnackbarHost(
              child: MScaffold(body: SizedBox.expand(), key: left),
            ),
          ),
          Expanded(
            child: MSnackbarHost(
              child: MScaffold(body: SizedBox.expand(), key: right),
            ),
          ),
        ],
      ),
    );
    final first = tester.element(find.byKey(left));
    final second = tester.element(find.byKey(right));
    final stale = MSnackbar.show(first, message: 'old', duration: null);
    final dismiss = MSnackbar.show(first, message: 'new', duration: null);
    final cancel = MSnackbar.show(second, message: 'cancel', duration: null);
    cancel();
    stale();
    await tester.pumpAndSettle();
    expect(find.text('cancel'), findsNothing);
    MSnackbar.show(second, message: 'other', duration: null);
    await tester.pumpAndSettle();
    expect(find.text('old'), findsNothing);
    expect(find.text('new'), findsOneWidget);
    expect(Overlay.of(first), isNot(same(Overlay.of(second))));
    expect(
      Overlay.of(first),
      isNot(same(Overlay.of(first, rootOverlay: true))),
    );
    expect(
      Overlay.of(tester.element(find.text('new'))),
      same(Overlay.of(first)),
    );
    expect(
      Overlay.of(tester.element(find.text('other'))),
      same(Overlay.of(second)),
    );
    MSnackbar.show(first, message: 'replacement', duration: null);
    dismiss();
    await tester.pumpAndSettle();
    expect(find.text('new'), findsNothing);
    expect(find.text('replacement'), findsOneWidget);
    expect(find.text('other'), findsOneWidget);
  });

  testWidgets('compact host centers above its navigation clearance', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(500, 800);
    addTearDown(tester.view.reset);
    await pump(
      tester,
      home: const MSnackbarHost(
        bottomInset: 64,
        child: MScaffold(body: SizedBox.expand()),
      ),
    );
    MSnackbar.show(
      tester.element(find.byType(MScaffold)),
      message: 'compact',
      duration: null,
    );
    await tester.pumpAndSettle();
    final bar = find
        .ancestor(of: find.text('compact'), matching: find.byType(DecoratedBox))
        .first;
    expect(tester.getBottomLeft(bar), const Offset(40, 724));
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    tester.view.viewPadding = const FakeViewPadding(bottom: 200);
    tester.view.padding = const FakeViewPadding(bottom: 20);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(bar), const Offset(40, 524));
    tester.view.viewPadding = const FakeViewPadding(bottom: 20);
    tester.view.padding = const FakeViewPadding();
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(bar), const Offset(40, 544));
    await pump(
      tester,
      home: const MSnackbarHost(
        bottomInset: 80,
        child: MScaffold(body: SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(bar), const Offset(40, 528));
    tester.view.resetViewInsets();
    tester.view.resetViewPadding();
    tester.view.physicalSize = const Size(600, 800);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(bar), const Offset(576, 696));
    tester.view.physicalSize = const Size(840, 800);
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(bar), const Offset(816, 696));
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
    );
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(bar), const Offset(816, 776));
  });

  testWidgets('first mouse enter pauses a hosted snackbar in touch density', (
    tester,
  ) async {
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
    );
    MSnackbar.show(
      tester.element(find.byType(MScaffold)),
      message: 'first mouse',
      duration: const Duration(seconds: 1),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('first mouse')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('first mouse'), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(find.text('first mouse'), findsNothing);
  });

  testWidgets('without a host the original close button stays visible', (
    tester,
  ) async {
    await pump(tester, density: const MuiDensity.pointer());
    MSnackbar.show(
      page,
      message: 'legacy',
      duration: const Duration(seconds: 1),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final close = find.byIcon(LucideIcons.x);
    expect(close, findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('legacy')));
    await tester.pump(const Duration(seconds: 2));
    expect(close, findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(close, findsOneWidget);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(find.text('legacy'), findsNothing);
  });

  testWidgets('pointer hover pauses and resumes the remaining duration', (
    tester,
  ) async {
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
      density: const MuiDensity.pointer(),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    MSnackbar.show(
      tester.element(find.byType(MScaffold)),
      message: 'hover',
      bottom: 40,
      duration: const Duration(seconds: 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    final bar = find
        .ancestor(of: find.text('hover'), matching: find.byType(DecoratedBox))
        .first;
    expect(tester.getBottomRight(bar), const Offset(776, 560));
    expect(find.byIcon(LucideIcons.x), findsNothing);
    await mouse.moveTo(tester.getCenter(find.text('hover')));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(LucideIcons.x), findsOneWidget);
    expect(find.text('hover'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(find.byIcon(LucideIcons.x), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('hover'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('hover'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets(
    'persistent hosted snackbar close button stays keyboard-reachable when mouse is away',
    (tester) async {
      await pump(
        tester,
        home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
        density: const MuiDensity.pointer(),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      MSnackbar.show(
        tester.element(find.byType(MScaffold)),
        message: 'Persistent desktop',
        duration: null,
      );
      await tester.pumpAndSettle();

      // Close icon is hidden while mouse is away and unfocused.
      expect(find.byIcon(LucideIcons.x), findsNothing);

      // Tabbing into the snackbar focuses the close button and reveals the icon.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(find.byIcon(LucideIcons.x), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Persistent desktop'), findsNothing);
    },
  );

  testWidgets(
    'reduced motion preserves toast and snackbar countdown durations',
    (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MuiTestApp(
            home: MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
          ),
        ),
      );
      final ctx = tester.element(find.byType(MScaffold));
      MSnackbar.show(
        ctx,
        message: 'Timed undo',
        duration: const Duration(seconds: 5),
        action: const MSnackbarAction(label: 'Undo', onPressed: _noop),
      );
      MSnackbar.showToast(ctx, message: 'Timed toast', icon: LucideIcons.info);
      await tester.pump();
      // Under reduced motion without AnimationBehavior.preserve, 3s -> 150ms and 5s -> 250ms.
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Timed toast'), findsOneWidget);
      expect(find.text('Timed undo'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2, milliseconds: 100));
      await tester.pump();
      expect(find.text('Timed toast'), findsNothing);
      expect(find.text('Timed undo'), findsOneWidget);

      await tester.pump(const Duration(seconds: 2, milliseconds: 100));
      await tester.pump();
      expect(find.text('Timed undo'), findsNothing);
    },
  );

  testWidgets(
    'timed actionable snackbar is keyboard focusable and pauses countdown while focused',
    (tester) async {
      var undone = false;
      await pump(
        tester,
        density: const MuiDensity.pointer(),
        home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
      );
      MSnackbar.show(
        tester.element(find.byType(MScaffold)),
        message: 'Moved to bin',
        duration: const Duration(seconds: 2),
        action: MSnackbarAction(label: 'Undo', onPressed: () => undone = true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Tab focuses the Undo action and pauses the countdown.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Moved to bin'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(undone, isTrue);
      expect(find.text('Moved to bin'), findsNothing);
    },
  );

  testWidgets('double-tapping snackbar action executes onPressed only once', (
    tester,
  ) async {
    await pump(
      tester,
      home: const MSnackbarHost(child: MScaffold(body: SizedBox.expand())),
    );
    var runs = 0;
    MSnackbar.show(
      tester.element(find.byType(MScaffold)),
      message: 'Deleted',
      action: MSnackbarAction(label: 'Undo', onPressed: () => runs++),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(runs, 1);
  });

  testWidgets(
    'obscured MSnackbarHost blocks keyboard focus and releases held focus so countdown resumes',
    (tester) async {
      final obscured = ValueNotifier(true);
      addTearDown(obscured.dispose);
      var undone = 0;

      await pump(
        tester,
        density: const MuiDensity.pointer(),
        home: ValueListenableBuilder(
          valueListenable: obscured,
          builder: (_, isObscured, _) => MSnackbarHost(
            obscured: isObscured,
            child: const MScaffold(body: SizedBox.expand()),
          ),
        ),
      );
      final ctx = tester.element(find.byType(MScaffold));

      // When already obscured, Tab + Enter cannot focus or activate Undo.
      MSnackbar.show(
        ctx,
        message: 'Hidden undo',
        duration: null,
        action: MSnackbarAction(label: 'Undo', onPressed: () => undone++),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(undone, 0);
      MSnackbar.dismiss(ctx);
      await tester.pumpAndSettle();

      // When visible, focusing Undo pauses countdown; flipping obscured=true
      // clears focus so Enter does nothing and the countdown resumes.
      obscured.value = false;
      await tester.pumpAndSettle();
      MSnackbar.show(
        ctx,
        message: 'Timed undo',
        duration: const Duration(seconds: 2),
        action: MSnackbarAction(label: 'Undo', onPressed: () => undone++),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Timed undo', skipOffstage: false), findsOneWidget);

      obscured.value = true;
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(undone, 0);

      // Countdown should resume and dismiss the obscured snackbar.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Timed undo', skipOffstage: false), findsNothing);
    },
  );
}

void _noop() {}

class _OnDispose extends StatefulWidget {
  const _OnDispose({required this.onDispose});
  final VoidCallback onDispose;

  @override
  State<_OnDispose> createState() => _OnDisposeState();
}

class _OnDisposeState extends State<_OnDispose> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
