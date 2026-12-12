import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kLongPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MHapticsScope and MHaptics', () {
    testWidgets(
      'inherits enabled and preserves parent driver on nested override',
      (tester) async {
        final events = <MHapticType>[];
        final MHapticsDriver driver = events.add;
        late BuildContext outerContext;
        late BuildContext disabledContext;
        late BuildContext reenabledContext;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: driver,
            home: Builder(
              builder: (outer) {
                outerContext = outer;
                return MHapticsScope(
                  enabled: false,
                  child: Builder(
                    builder: (disabled) {
                      disabledContext = disabled;
                      return MHapticsScope(
                        enabled: true,
                        child: Builder(
                          builder: (reenabled) {
                            reenabledContext = reenabled;
                            return const SizedBox.shrink();
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        );

        expect(MHapticsScope.isEnabledOf(outerContext), isTrue);
        expect(MHapticsScope.isEnabledOf(disabledContext), isFalse);
        expect(MHapticsScope.isEnabledOf(reenabledContext), isTrue);
        expect(MHapticsScope.readDriver(disabledContext), same(driver));
        expect(MHapticsScope.readDriver(reenabledContext), same(driver));

        MHaptics.selection(outerContext);
        MHaptics.selection(disabledContext);
        MHaptics.light(reenabledContext);

        expect(events, [MHapticType.selection, MHapticType.light]);
      },
    );

    testWidgets('MuiApp(hapticsEnabled: false) silences all triggers', (
      tester,
    ) async {
      final events = <MHapticType>[];
      late BuildContext bodyContext;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsEnabled: false,
          hapticsDriver: events.add,
          home: Builder(
            builder: (context) {
              bodyContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      for (final type in MHapticType.values) {
        MHaptics.trigger(bodyContext, type);
      }
      expect(events, isEmpty);
    });

    for (final platform in const [
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      testWidgets('stays silent on desktop platform $platform', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final events = <MHapticType>[];
        late BuildContext bodyContext;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: Builder(
              builder: (context) {
                bodyContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        MHaptics.selection(bodyContext);
        MHaptics.heavy(bodyContext);
        MHaptics.error(bodyContext);
        expect(events, isEmpty);
      });
    }

    testWidgets(
      'suppresses triggers under mouse input and restores them on touch',
      (tester) async {
        final events = <MHapticType>[];
        late BuildContext bodyContext;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: Builder(
                builder: (context) {
                  bodyContext = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        );

        MHaptics.selection(bodyContext);
        expect(events, [MHapticType.selection]);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(20, 20));
        await mouse.moveTo(const Offset(40, 40));
        // Live pointer kind updates synchronously before the next frame.
        expect(MInputScope.readPointerKind(bodyContext), MPointerKind.mouse);
        MHaptics.selection(bodyContext);
        expect(events, [MHapticType.selection]);
        await tester.pump();
        await mouse.removePointer();

        final touch = await tester.createGesture(kind: PointerDeviceKind.touch);
        await touch.down(const Offset(50, 50));
        // Touch restores haptics immediately before pumping a frame.
        expect(MInputScope.readPointerKind(bodyContext), MPointerKind.touch);
        MHaptics.light(bodyContext);
        expect(events, [MHapticType.selection, MHapticType.light]);
        await touch.up();
        await tester.pump();
      },
    );

    testWidgets(
      'swallows sync and async PlatformException / MissingPluginException',
      (tester) async {
        var value = false;
        Object errorToThrow = PlatformException(code: 'unavailable');
        var throwAsync = false;

        Future<void> failingDriver(MHapticType _) {
          if (throwAsync) return Future<void>.error(errorToThrow);
          throw errorToThrow;
        }

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: failingDriver,
            home: MScaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) => MSwitch(
                    value: value,
                    onChanged: (next) => setState(() => value = next),
                  ),
                ),
              ),
            ),
          ),
        );

        // Sync PlatformException
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();
        expect(value, isTrue);

        // Sync MissingPluginException
        errorToThrow = MissingPluginException('missing');
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();
        expect(value, isFalse);

        // Async PlatformException
        throwAsync = true;
        errorToThrow = PlatformException(code: 'async_err');
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();
        expect(value, isTrue);

        // Async MissingPluginException
        errorToThrow = MissingPluginException('async_missing');
        await tester.tap(find.byType(MSwitch));
        await tester.pumpAndSettle();
        expect(value, isFalse);
      },
    );
  });

  group('Component haptics integration', () {
    testWidgets('MSwitch emits toggleOn and toggleOff', (tester) async {
      final events = <MHapticType>[];
      var value = false;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsDriver: events.add,
          home: MScaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) => MSwitch(
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(MSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);

      await tester.tap(find.byType(MSwitch));
      await tester.pumpAndSettle();
      expect(value, isFalse);

      expect(events, [MHapticType.toggleOn, MHapticType.toggleOff]);
    });

    testWidgets('MSlider emits tick for discrete values', (tester) async {
      final events = <MHapticType>[];
      var value = 0.0;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsDriver: events.add,
          home: MScaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: StatefulBuilder(
                  builder: (context, setState) => MSlider(
                    value: value,
                    divisions: 4,
                    onChanged: (next) => setState(() => value = next),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final rect = tester.getRect(find.byType(MSlider));
      // Tap center (0.5 -> division 2)
      await tester.tapAt(rect.center);
      await tester.pump();
      expect(value, closeTo(0.5, 0.01));
      expect(events, [MHapticType.tick]);

      // Drag from 0.5 to 0.75 then 1.0
      final gesture = await tester.startGesture(rect.center);
      await gesture.moveTo(
        Offset(rect.left + rect.width * 0.75, rect.center.dy),
      );
      await tester.pump();
      await gesture.moveTo(Offset(rect.right - 2, rect.center.dy));
      await tester.pump();
      // Stay pinned at max — should not fire extra ticks
      await gesture.moveTo(Offset(rect.right + 40, rect.center.dy));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(value, 1.0);
      expect(events, [MHapticType.tick, MHapticType.tick, MHapticType.tick]);
    });

    testWidgets(
      'MSlider continuous emits medium once on edge transition and does not repeat while pinned',
      (tester) async {
        final events = <MHapticType>[];
        var value = 0.5;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: Center(
                child: SizedBox(
                  width: 240,
                  child: StatefulBuilder(
                    builder: (context, setState) => MSlider(
                      value: value,
                      onChanged: (next) => setState(() => value = next),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final rect = tester.getRect(find.byType(MSlider));
        final gesture = await tester.startGesture(rect.center);
        // Move within interior — silent
        await gesture.moveTo(
          Offset(rect.left + rect.width * 0.7, rect.center.dy),
        );
        await tester.pump();
        expect(events, isEmpty);

        // Hit max edge — fires medium once
        await gesture.moveTo(Offset(rect.right, rect.center.dy));
        await tester.pump();
        expect(events, [MHapticType.medium]);

        // Keep dragging past max — must stay silent while pinned
        await gesture.moveTo(Offset(rect.right + 30, rect.center.dy));
        await tester.pump();
        await gesture.moveTo(Offset(rect.right + 60, rect.center.dy));
        await tester.pump();
        expect(events, [MHapticType.medium]);

        // Move back to interior then hit min edge — fires medium once
        await gesture.moveTo(rect.center);
        await tester.pump();
        await gesture.moveTo(Offset(rect.left, rect.center.dy));
        await tester.pump();
        await gesture.moveTo(Offset(rect.left - 30, rect.center.dy));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(value, 0.0);
        expect(events, [MHapticType.medium, MHapticType.medium]);
      },
    );

    testWidgets(
      'MSegmentedControl emits selection on unselected tap and keyboard move, silent on selected re-tap',
      (tester) async {
        final events = <MHapticType>[];
        var selected = 0;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) => MSegmentedControl<int>(
                    selected: selected,
                    onChanged: (next) => setState(() => selected = next),
                    options: const [
                      MSegmentOption(value: 0, label: 'Day'),
                      MSegmentOption(value: 1, label: 'Week'),
                      MSegmentOption(value: 2, label: 'Month'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        // Re-tap already selected segment -> silent
        await tester.tap(find.text('Day'));
        await tester.pump();
        expect(events, isEmpty);

        // Tap unselected segment -> selection
        await tester.tap(find.text('Week'));
        await tester.pump();
        expect(selected, 1);
        expect(events, [MHapticType.selection]);

        // Focus active segment and navigate right via arrow key -> selection
        Focus.of(tester.element(find.text('Week'))).requestFocus();
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text('Week'))).hasPrimaryFocus,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(selected, 2);
        expect(events, [MHapticType.selection, MHapticType.selection]);
      },
    );

    testWidgets('MTimeWheel emits tick on scroll and stays silent on sync', (
      tester,
    ) async {
      final events = <MHapticType>[];
      var hour = 8;
      var minute = 30;
      late StateSetter update;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsDriver: events.add,
          home: MScaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return MTimeWheel(
                  hour: hour,
                  minute: minute,
                  onChanged: (h, m) => setState(() {
                    hour = h;
                    minute = m;
                  }),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Programmatic update should not emit haptics
      update(() {
        hour = 10;
        minute = 15;
      });
      await tester.pumpAndSettle();
      expect(events, isEmpty);

      // User scroll on hour wheel should emit tick
      final bounds = tester.getRect(find.byType(MTimeWheel));
      await tester.dragFrom(
        Offset(bounds.left + 20, bounds.center.dy),
        const Offset(0, -60),
      );
      await tester.pumpAndSettle();

      expect(hour, isNot(10));
      expect(events, isNotEmpty);
      expect(events, everyElement(MHapticType.tick));
    });

    testWidgets(
      'MDatePicker emits selection on day / year / month and light on Today',
      (tester) async {
        final events = <MHapticType>[];
        final today = DateTime.now();
        final initial = DateTime(
          today.year,
          today.month,
          today.day == 1 ? 2 : 1,
        );
        final first = DateTime(today.year - 2, 1, 1);
        final last = DateTime(today.year + 2, 12, 31);

        await tester.pumpWidget(
          MuiTestApp(
            locale: const Locale('en', 'US'),
            hapticsDriver: events.add,
            home: MScaffold(
              body: Center(
                child: Builder(
                  builder: (context) => MButton(
                    label: 'Pick',
                    onPressed: () {
                      MDatePicker.show(
                        context,
                        initial: initial,
                        first: first,
                        last: last,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        // Opening via MButton stays silent
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        expect(events, isEmpty);

        // Tap another day cell distinct from both initial and today -> selection
        final otherDay = [
          15,
          16,
          17,
        ].firstWhere((d) => d != initial.day && d != today.day);
        await tester.tap(find.text('$otherDay'));
        await tester.pumpAndSettle();
        expect(events, [MHapticType.selection]);

        // Tap Today quick action -> light
        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();
        expect(events, [MHapticType.selection, MHapticType.light]);

        // Open year/month picker, tap a different year, then tap a month -> selection x2
        await tester.tap(find.byIcon(LucideIcons.chevronDown));
        await tester.pumpAndSettle();
        await tester.tap(find.text('${today.year - 1}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Jan'));
        await tester.pumpAndSettle();
        expect(events, [
          MHapticType.selection,
          MHapticType.light,
          MHapticType.selection,
          MHapticType.selection,
        ]);
      },
    );

    testWidgets(
      'LockPinPad emits selection on digit/backspace and error on reject',
      (tester) async {
        final events = <MHapticType>[];
        final controller = LockPinPadController();

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: Center(
                child: LockPinPad(
                  title: 'Enter PIN',
                  controller: controller,
                  onCompleted: (_) {},
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('1'));
        await tester.pump();
        await tester.tap(find.byIcon(LucideIcons.delete));
        await tester.pump();
        controller.reject();
        await tester.pumpAndSettle();

        expect(events, [
          MHapticType.selection,
          MHapticType.selection,
          MHapticType.error,
        ]);
      },
    );

    testWidgets('Toast emits success and error while info stays silent', (
      tester,
    ) async {
      final events = <MHapticType>[];
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        MuiTestApp(
          navigatorKey: navigatorKey,
          hapticsDriver: events.add,
          builder: (_, child) =>
              MToastHost(navigatorKey: navigatorKey, child: child!),
          home: const MScaffold(body: SizedBox.expand()),
        ),
      );

      toast.info(message: 'Copied');
      await tester.pump();
      expect(events, isEmpty);

      toast.success(message: 'Saved');
      await tester.pump();
      expect(events, [MHapticType.success]);

      toast.error(message: 'Failed');
      await tester.pump();
      expect(events, [MHapticType.success, MHapticType.error]);
    });

    testWidgets('MButton stays silent on tap', (tester) async {
      final events = <MHapticType>[];
      var tapped = false;

      await tester.pumpWidget(
        MuiTestApp(
          hapticsDriver: events.add,
          home: MScaffold(
            body: Center(
              child: MButton(label: 'Save', onPressed: () => tapped = true),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(tapped, isTrue);
      expect(events, isEmpty);
    });

    testWidgets(
      'MAlert emits heavy for destructive action and stays silent for ordinary actions',
      (tester) async {
        final events = <MHapticType>[];

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: Center(
                child: Builder(
                  builder: (context) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MButton(
                        label: 'Normal',
                        onPressed: () {
                          MAlert.confirm(
                            context,
                            title: 'Proceed?',
                            confirmLabel: 'Confirm',
                          );
                        },
                      ),
                      MButton(
                        label: 'Danger',
                        onPressed: () {
                          MAlert.confirm(
                            context,
                            title: 'Delete?',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Normal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(events, isEmpty);

        await tester.tap(find.text('Danger'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(events, [MHapticType.heavy]);
      },
    );

    testWidgets(
      'MChip remove emits light while ordinary tap stays silent, and MChipBar / MSwatchRow / MGlassNavBar emit selection',
      (tester) async {
        final events = <MHapticType>[];
        var chipBarSelected = 'a';
        var swatchSelected = kColorSwatches.first;
        var navIndex = 0;

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            home: MScaffold(
              body: StatefulBuilder(
                builder: (context, setState) => Column(
                  spacing: 12,
                  children: [
                    MChip(label: 'Tag', onTap: () {}, onRemove: () {}),
                    MChipBar<String>(
                      selected: chipBarSelected,
                      items: const [
                        MChipData(value: 'a', label: 'Alpha'),
                        MChipData(value: 'b', label: 'Beta'),
                      ],
                      onSelected: (v) => setState(() => chipBarSelected = v),
                    ),
                    MSwatchRow(
                      swatches: kColorSwatches.take(3).toList(),
                      selected: swatchSelected,
                      labelFor: (c) => c.toARGB32().toRadixString(16),
                      onSelected: (c) => setState(() => swatchSelected = c),
                    ),
                    MGlassNavBar(
                      selectedIndex: navIndex,
                      onDestinationSelected: (i) =>
                          setState(() => navIndex = i),
                      destinations: const [
                        MGlassNavDestination(
                          icon: Icon(LucideIcons.house),
                          label: 'Home',
                        ),
                        MGlassNavDestination(
                          icon: Icon(LucideIcons.settings),
                          label: 'Settings',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Ordinary MChip tap stays silent
        await tester.tap(find.text('Tag'));
        await tester.pump();
        expect(events, isEmpty);

        // MChip remove emits light
        await tester.tap(find.byIcon(LucideIcons.x));
        await tester.pump();
        expect(events, [MHapticType.light]);

        // MChipBar tap emits selection
        await tester.tap(find.text('Beta'));
        await tester.pump();
        expect(events, [MHapticType.light, MHapticType.selection]);

        // MSwatchRow: tapping already-selected swatch stays silent; different emits selection
        await tester.tap(find.byIcon(LucideIcons.check));
        await tester.pump();
        expect(events, [MHapticType.light, MHapticType.selection]);

        await tester.tap(
          find.bySemanticsLabel(kColorSwatches[1].toARGB32().toRadixString(16)),
        );
        await tester.pump();
        expect(events, [
          MHapticType.light,
          MHapticType.selection,
          MHapticType.selection,
        ]);

        // MGlassNavBar: re-tapping active tab stays silent; switching tab emits selection
        await tester.tap(find.text('Home'));
        await tester.pump();
        expect(events, [
          MHapticType.light,
          MHapticType.selection,
          MHapticType.selection,
        ]);

        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(events, [
          MHapticType.light,
          MHapticType.selection,
          MHapticType.selection,
          MHapticType.selection,
        ]);
      },
    );

    testWidgets('MRefresh emits light on armed and success/error on outcome', (
      tester,
    ) async {
      for (final (status, expectedOutcome) in const [
        (MRefreshStatus.success, MHapticType.success),
        (MRefreshStatus.error, MHapticType.error),
      ]) {
        final events = <MHapticType>[];
        final pending = Completer<MRefreshOutcome?>();

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: events.add,
            disableAnimations: true,
            home: MScaffold(
              body: MRefresh(
                onRefresh: () => pending.future,
                child: ListView.builder(
                  itemExtent: 60,
                  itemCount: 20,
                  itemBuilder: (_, index) => Text('Row $index'),
                ),
              ),
            ),
          ),
        );

        await tester.drag(find.byType(ListView), const Offset(0, 180));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(events, [MHapticType.light]);

        pending.complete(MRefreshOutcome(status: status));
        await tester.pumpAndSettle();
        expect(events, [MHapticType.light, expectedOutcome]);
      }
    });

    testWidgets(
      'MReorderableList and MSliverReorderableSettingGroup emit medium on drag start and selection on reorder',
      (tester) async {
        final listEvents = <MHapticType>[];
        var ids = [0, 1, 2];

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: listEvents.add,
            home: MScaffold(
              body: SizedBox(
                height: 200,
                width: 240,
                child: StatefulBuilder(
                  builder: (context, setState) => MReorderableList(
                    padding: EdgeInsets.zero,
                    itemIds: ids,
                    onReorderItem: (from, to) => setState(() {
                      final next = [...ids];
                      next.insert(to, next.removeAt(from));
                      ids = next;
                    }),
                    itemBuilder: (context, index) =>
                        SizedBox(height: 56, child: Text('Item ${ids[index]}')),
                  ),
                ),
              ),
            ),
          ),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Item 0')),
        );
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 10));
        for (var step = 0; step < 10; step++) {
          await gesture.moveBy(const Offset(0, 11));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pumpAndSettle();
        expect(listEvents, [MHapticType.medium, MHapticType.selection]);

        final groupEvents = <MHapticType>[];
        var groupItems = ['A', 'B', 'C'];

        await tester.pumpWidget(
          MuiTestApp(
            hapticsDriver: groupEvents.add,
            home: MScaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CustomScrollView(
                  slivers: [
                    MSliverReorderableSettingGroup<String>(
                      items: groupItems,
                      onReorder: (from, to) => setState(() {
                        final next = [...groupItems];
                        next.insert(to, next.removeAt(from));
                        groupItems = next;
                      }),
                      itemBuilder: (context, item, handle) =>
                          MListTile(title: 'Group $item', trailing: handle),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final handle = find.byIcon(LucideIcons.gripVertical).first;
        final drag = await tester.startGesture(tester.getCenter(handle));
        for (var step = 0; step < 6; step++) {
          await drag.moveBy(const Offset(0, 4));
          await tester.pump();
        }
        expect(groupEvents, [MHapticType.medium]);
        await drag.moveBy(const Offset(0, 120));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
        expect(groupEvents, [MHapticType.medium, MHapticType.selection]);
      },
    );

    testWidgets(
      'defaultMuiHapticsDriver falls back to Flutter HapticFeedback when Pigeon channel is absent',
      (tester) async {
        final calls = <MethodCall>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            calls.add(call);
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        await tester.runAsync(
          () => defaultMuiHapticsDriver(MHapticType.success),
        );
        expect(calls, hasLength(1));
        expect(calls.single.method, 'HapticFeedback.vibrate');
        expect(
          calls.single.arguments,
          'HapticFeedbackType.successNotification',
        );
      },
    );
  });
}
