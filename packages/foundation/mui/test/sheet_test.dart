import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/action_bar.dart' show MActionBar;
import 'package:mui/src/components/basic/icon_disc.dart';
import 'package:mui/src/components/basic/option_highlight.dart';
import 'package:mui/src/themes/color/radix_scales.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

void main() {
  Widget host(
    void Function(BuildContext context) onReady, {
    MuiDensity density = const MuiDensity.touch(),
  }) {
    final body = Builder(
      builder: (context) => Center(
        child: MButton(
          variant: .plain,
          onPressed: () => onReady(context),
          label: 'open',
        ),
      ),
    );
    return MuiTestApp(
      theme: density == const MuiDensity.touch()
          ? _mui
          : buildMuiTheme(brightness: Brightness.light, density: density),
      locale: const Locale('zh'),
      home: MScaffold(body: body),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  void compact(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 1800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  group('MSheet.show', () {
    testWidgets('返回被点动作的 value，点遮罩返回 null', (tester) async {
      String? result = 'sentinel';
      await tester.pumpWidget(
        host((context) async {
          result = await MSheet.show<String>(
            context,
            builder: (_) => const MSheetScaffold<String>(
              title: 'WebDAV',
              actions: [
                MAction(label: '取消'),
                MAction(label: '保存', value: 'saved', isPrimary: true),
              ],
              child: Text('表单占位'),
            ),
          );
        }),
      );

      await open(tester);
      expect(find.text('WebDAV'), findsOneWidget);
      expect(find.text('表单占位'), findsOneWidget);

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(result, 'saved');

      await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('动作条在内容之下，且不随内容滚动', (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => MSheetScaffold<void>(
              title: '长表单',
              actions: const [MAction(label: '保存', isPrimary: true)],
              child: Column(
                mainAxisSize: .min,
                children: [
                  for (var i = 0; i < 40; i++)
                    SizedBox(height: 40, child: Text('行 $i')),
                ],
              ),
            ),
          ),
        ),
      );
      await open(tester);

      final actionPanel = tester.widget<Container>(
        find
            .ancestor(
              of: find.byType(MActionBar<void>),
              matching: find.byType(Container),
            )
            .first,
      );
      final divider =
          (actionPanel.decoration! as BoxDecoration).border! as Border;
      final grayA6 = radixGray.light.alpha[5];
      expect(divider.top.color, grayA6.withValues(alpha: grayA6.a * .45));
      final footer = tester.getRect(find.text('保存'));
      final title = tester.getRect(find.text('长表单'));
      expect(title.top, lessThan(footer.top));

      await tester.drag(find.text('行 3'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('保存')), footer);
    });

    testWidgets(
      'sliver rows build on demand and hand a downward drag to the sheet',
      (tester) async {
        compact(tester);
        final built = <int>{};
        await tester.pumpWidget(
          host(
            (context) => MSheet.show<void>(
              context,
              builder: (_) => MSheetScaffold<void>(
                slivers: [
                  SliverList.builder(
                    itemCount: 1000,
                    itemBuilder: (_, index) {
                      built.add(index);
                      return SizedBox(height: 50, child: Text('row $index'));
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await open(tester);
        expect(built, contains(0));
        expect(built.length, lessThan(100));
        final sheet = find.byType(MSheetScaffold<void>);
        final top = tester.getTopLeft(sheet).dy;
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('row 0')),
        );
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        await gesture.moveBy(const Offset(0, 100));
        await tester.pump();
        expect(tester.getTopLeft(sheet).dy, greaterThan(top + 50));
        await gesture.moveBy(const Offset(0, 300));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
      },
    );

    testWidgets('long sheet titles use at most two lines with an ellipsis', (
      tester,
    ) async {
      compact(tester);
      final title = 'Very long place name ' * 100;
      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => MSheetScaffold<void>(
              title: title,
              slivers: const [SliverToBoxAdapter(child: Text('entry'))],
            ),
          ),
        ),
      );
      await open(tester);
      final heading = tester.widget<Text>(find.text(title));
      expect(heading.maxLines, 2);
      expect(heading.overflow, TextOverflow.ellipsis);
      expect(find.text('entry').hitTestable(), findsOneWidget);
    });
  });

  group('容器形态', () {
    Future<void> openPlain(WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => const MSheetScaffold<void>(
              title: '同步方式',
              child: SizedBox(height: 120),
            ),
          ),
        ),
      );
      await open(tester);
    }

    testWidgets('touch + compact：360 宽时贴住屏幕下沿', (tester) async {
      compact(tester);

      await openPlain(tester);
      final rect = tester.getRect(find.byType(MSheetScaffold<void>));
      expect(rect.bottom, 600, reason: '不是浮起卡，底边贴屏');
      expect(rect.width, 360);
      expect(rect.center.dx, 180);
    });

    testWidgets(
      'a pointer sheet stays centered and completes once at any width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);
        final results = <String?>[];
        var draft = '';
        await tester.pumpWidget(
          host((context) async {
            results.add(
              await MSheet.show<String>(
                context,
                builder: (context) => Column(
                  key: const ValueKey('draft form'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MField(onChanged: (text) => draft = text),
                    MButton(
                      variant: .plain,
                      onPressed: () => Navigator.pop(context, draft),
                      label: 'Save',
                    ),
                  ],
                ),
              ),
            );
          }, density: const MuiDensity.pointer()),
        );
        await open(tester);
        final card = find.byKey(const ValueKey('draft form'));
        expect(tester.getRect(card).center, const Offset(400, 300));
        expect(tester.getSize(card).width, 560);
        await tester.enterText(find.byType(MField), 'draft');
        for (final (width, expectedWidth) in [(360.0, 304.0), (900.0, 560.0)]) {
          tester.view.physicalSize = Size(width, 600);
          await tester.pumpAndSettle();
          expect(tester.getRect(card).center, Offset(width / 2, 300));
          expect(tester.getSize(card).width, expectedWidth);
          expect(find.text('draft'), findsOneWidget);
          expect(results, isEmpty);
        }
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(results, ['draft']);
      },
    );

    testWidgets(
      'pointer picker and actions use narrower default width and clamp cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(900, 700);
        addTearDown(tester.view.reset);
        for (final isPicker in [true, false]) {
          await tester.pumpWidget(
            host(
              (context) => isPicker
                  ? MSheet.picker<int>(
                      context,
                      title: 'Choose',
                      options: const [MSheetOption(value: 1, label: 'One')],
                    )
                  : MSheet.actions<int>(
                      context,
                      title: 'Share',
                      options: const [MSheetOption(value: 1, label: 'PDF')],
                    ),
              density: const MuiDensity.pointer(),
            ),
          );
          await open(tester);
          final surface = find.byType(MSurface).last;
          expect(tester.getSize(surface).width, 400);
          tester.view.physicalSize = const Size(360, 700);
          await tester.pumpAndSettle();
          expect(tester.getSize(surface).width, 304);
          tester.view.physicalSize = const Size(900, 700);
          await tester.tapAt(const Offset(4, 4));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'pointer MSheetScaffold avoids double top padding on untitled and folded headers',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(900, 700);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          host(
            (context) => MSheet.show<void>(
              context,
              builder: (_) =>
                  const MSheetScaffold<void>(child: Text('Untitled body')),
            ),
            density: const MuiDensity.pointer(),
          ),
        );
        await open(tester);
        var panel = tester.getRect(
          find
              .ancestor(
                of: find.text('Untitled body'),
                matching: find.byType(MSurface),
              )
              .first,
        );
        expect(
          tester.getTopLeft(find.text('Untitled body')).dy - panel.top,
          16,
        );
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();

        tester.view.physicalSize = const Size(900, 260);
        await tester.pumpWidget(
          host(
            (context) => MSheet.show<void>(
              context,
              builder: (_) => const MSheetScaffold<void>(
                title: 'Folded title',
                actions: [MAction(label: 'OK', isPrimary: true)],
                child: SizedBox(height: 300),
              ),
            ),
            density: const MuiDensity.pointer(),
          ),
        );
        await open(tester);
        panel = tester.getRect(
          find
              .ancestor(
                of: find.text('Folded title'),
                matching: find.byType(MSurface),
              )
              .first,
        );
        expect(tester.getTopLeft(find.text('Folded title')).dy - panel.top, 16);
      },
    );

    for (final dismissible in [true, false]) {
      testWidgets(
        'command-period honors centered MSheet barrierDismissible=$dismissible',
        (tester) async {
          await tester.pumpWidget(
            const MuiTestApp(
              density: MuiDensity.pointer(),
              platform: TargetPlatform.macOS,
              home: Text('Anchor'),
            ),
          );
          MSheet.show<void>(
            tester.element(find.text('Anchor')),
            barrierDismissible: dismissible,
            builder: (_) => const MSheetScaffold<void>(
              title: 'Sheet dialog',
              child: Text('Body'),
            ),
          );
          await tester.pumpAndSettle();
          await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.period);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
          await tester.pumpAndSettle();
          expect(
            find.text('Sheet dialog'),
            dismissible ? findsNothing : findsOneWidget,
          );
        },
      );
    }

    testWidgets('内容超过可用高度时滚动，不再被自定义上限截断', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => MSheetScaffold<void>(
              title: '长表单',
              actions: const [MAction(label: '保存', isPrimary: true)],
              child: Column(
                mainAxisSize: .min,
                children: [
                  for (var i = 0; i < 60; i++)
                    SizedBox(height: 40, child: Text('行 $i')),
                ],
              ),
            ),
          ),
        ),
      );
      await open(tester);

      final rect = tester.getRect(find.byType(MSheetScaffold<void>));
      expect(rect.bottom, 800);
      expect(rect.top, 48, reason: '够高就该顶满，不留 10% 的自定义余量');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a centered sheet uses pointer-sized actions', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          home: MScaffold(body: Text('Page')),
        ),
      );
      final context = tester.element(find.text('Page'));
      MSheet.picker<int>(
        context,
        title: 'Mode',
        cancelLabel: 'Cancel',
        options: const [MSheetOption(value: 1, label: 'One')],
      ).ignore();
      await tester.pumpAndSettle();
      final panel = tester.getRect(
        find
            .ancestor(of: find.text('Mode'), matching: find.byType(MSurface))
            .first,
      );
      expect(tester.getTopLeft(find.text('Mode')).dy - panel.top, 16);
      final action = find.ancestor(
        of: find.text('Cancel'),
        matching: find.byType(MInkWell),
      );
      expect(tester.getSize(action).height, 32);
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
    });
  });

  group('下拉关闭的边角', () {
    testWidgets('矮窗口下头部折进滚动区，不撑破 Column', (tester) async {
      tester.view.physicalSize = const Size(1200, 540);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => const MSheetScaffold<void>(
              title: 'WebDAV',
              subtitle: '已配置',
              icon: LucideIcons.cloud,
              actions: [
                MAction(label: '取消'),
                MAction(label: '保存', isPrimary: true),
              ],
              child: SizedBox(height: 400),
            ),
          ),
        ),
      );
      await open(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('保存'), findsOneWidget, reason: '动作条不能被挤掉');
    });
  });

  group('无障碍', () {
    testWidgets('选中的选项行带 isSelected 标志', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          (context) => MSheet.picker<int>(
            context,
            title: '同步方式',
            selected: 1,
            options: const [
              MSheetOption(value: 1, label: 'WebDAV'),
              MSheetOption(value: 2, label: 'S3 / MinIO'),
            ],
          ),
        ),
      );
      await open(tester);

      for (final (label, selected) in [
        ('WebDAV', true),
        ('S3 / MinIO', false),
      ]) {
        final node = tester.getSemantics(find.text(label));
        expect(find.semantics.byLabel(label).evaluate().single.id, node.id);
        expect(node.flagsCollection.isSelected == .isTrue, selected);
        expect(node.flagsCollection.isChecked == .isTrue, selected);
        expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(node.flagsCollection.isButton, isFalse);
      }
      tester.semantics.tap(find.semantics.byLabel('WebDAV'));
      await tester.pumpAndSettle();
      expect(find.text('同步方式'), findsNothing);
      handle.dispose();
    });
  });

  for (final optionEnabled in [false, true]) {
    for (final hasCallback in [false, true]) {
      testWidgets('option enabled=$optionEnabled, callback=$hasCallback', (
        tester,
      ) async {
        final enabled = optionEnabled && hasCallback;
        var taps = 0;
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: MSheetOptionTile<int>(
                option: MSheetOption(
                  value: 1,
                  label: 'Option',
                  enabled: optionEnabled,
                ),
                selected: true,
                onTap: hasCallback ? () => taps++ : null,
              ),
            ),
          ),
        );
        final label = find.text('Option');
        final node = tester.getSemantics(label);
        expect(
          node.flagsCollection.isEnabled,
          enabled ? Tristate.isTrue : Tristate.isFalse,
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), enabled);
        final opacity = tester.widget<Opacity>(
          find
              .ancestor(
                of: find.byType(MListTile),
                matching: find.byType(Opacity),
              )
              .first,
        );
        expect(
          opacity.opacity,
          enabled ? 1 : tester.element(label).theme.states.disabledOpacity,
        );
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
          tester.element(label).theme.colors.accentText,
        );
        await tester.tap(label);
        expect(taps, enabled ? 1 : 0);
      });
    }
  }

  testWidgets(
    'picker switches one solid highlight between mouse and keyboard',
    (tester) async {
      await tester.pumpWidget(
        MuiTestApp(
          accent: MuiAccent.blue,
          home: MSheetScaffold<void>(
            child: Column(
              mainAxisSize: .min,
              children: [
                for (final value in [1, 2])
                  MSheetOptionTile<int>(
                    option: MSheetOption(
                      value: value,
                      label: 'Option $value',
                      subtitle: 'Detail $value',
                      leading: const Icon(LucideIcons.cloud),
                    ),
                    selected: value == 1,
                    onTap: () {},
                  ),
              ],
            ),
          ),
        ),
      );
      final first = find.text('Option 1');
      final colors = tester.element(first).theme.colors;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(first));
      await tester.pumpAndSettle();
      void expectHighlight(int value) {
        for (final i in [1, 2]) {
          final label = find.text('Option $i');
          final ink = tester.widget<MInkWell>(
            find.ancestor(of: label, matching: find.byType(MInkWell)).first,
          );
          expect(ink.backgroundColor, i == value ? colors.accent : isNull);
          expect(
            tester.widget<Text>(label).style?.color,
            i == value ? colors.onAccent : colors.text,
          );
          expect(
            tester.widget<Text>(find.text('Detail $i')).style?.color,
            i == value ? colors.onAccent : colors.textMuted,
          );
          final icon = find.descendant(
            of: find.widgetWithText(MListTile, 'Option $i'),
            matching: find.byIcon(LucideIcons.cloud),
          );
          expect(
            IconTheme.of(tester.element(icon)).color,
            i == value ? colors.onAccent : colors.textMuted,
          );
        }
        expect(
          tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
          value == 1 ? colors.onAccent : colors.accentText,
        );
      }

      expectHighlight(1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expectHighlight(2);
      await mouse.moveBy(const Offset(1, 0));
      await tester.pumpAndSettle();
      expectHighlight(1);
    },
  );

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    testWidgets('${key.keyLabel} activates the hovered option after Tab', (
      tester,
    ) async {
      final activations = <int>[];
      await tester.pumpWidget(
        MuiTestApp(
          accent: MuiAccent.blue,
          home: Column(
            children: [
              for (final value in [1, 2])
                MSheetOptionTile<int>(
                  option: MSheetOption(value: value, label: 'Option $value'),
                  onTap: () => activations.add(value),
                ),
            ],
          ),
        ),
      );
      final first = find.text('Option 1');
      final second = find.text('Option 2');
      final accent = tester.element(first).theme.colors.accent;
      Color? fill(Finder label) => tester
          .widget<MInkWell>(
            find.ancestor(of: label, matching: find.byType(MInkWell)).first,
          )
          .backgroundColor;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(fill(first), accent);
      expect(fill(second), isNull);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(second));
      await tester.pumpAndSettle();
      expect(fill(first), isNull);
      expect(fill(second), accent);

      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(activations, [2]);
      expect(fill(first), isNull);
      expect(fill(second), accent);
    });
  }

  group('MSheet.picker', () {
    testWidgets('点中选项即返回其值，取消返回 null', (tester) async {
      int? picked = -1;
      await tester.pumpWidget(
        host((context) async {
          picked = await MSheet.picker<int>(
            context,
            title: '同步方式',
            selected: 1,
            options: const [
              MSheetOption(value: 1, label: 'WebDAV'),
              MSheetOption(value: 2, label: 'S3 / MinIO'),
            ],
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('S3 / MinIO'));
      await tester.pumpAndSettle();
      expect(picked, 2);

      await open(tester);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(picked, isNull);
    });

    testWidgets('enabled: false 的选项点不动', (tester) async {
      int? picked;
      await tester.pumpWidget(
        host((context) async {
          picked = await MSheet.picker<int>(
            context,
            title: '同步方式',
            options: const [
              MSheetOption(value: 1, label: 'WebDAV', enabled: false),
            ],
          );
        }),
      );
      await open(tester);
      await tester.tap(find.text('WebDAV'));
      await tester.pumpAndSettle();
      expect(find.text('同步方式'), findsOneWidget);
      expect(picked, isNull);
    });
  });

  testWidgets('picker options form one group with a mark on every row', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        (context) => MSheet.picker<int>(
          context,
          title: 'Theme',
          selected: 2,
          options: const [
            MSheetOption(value: 1, label: 'System'),
            MSheetOption(value: 2, label: 'Light'),
            MSheetOption(value: 3, label: 'Dark'),
          ],
        ),
      ),
    );
    await open(tester);
    expect(find.byType(MListGroup), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MListGroup),
        matching: find.byType(MListDivider),
      ),
      findsNWidgets(2),
    );
    final marks = tester
        .widgetList<OptionMark>(find.byType(OptionMark))
        .map((mark) => mark.selected);
    expect(marks, [false, true, false]);
    final group = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(MListGroup),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(group.color, radixGray.light.alpha[2]);
  });

  testWidgets('action rows carry no mark and read as buttons', (tester) async {
    final semantics = tester.ensureSemantics();
    String? picked;
    await tester.pumpWidget(
      host((context) async {
        picked = await MSheet.actions<String>(
          context,
          title: 'Share as',
          options: const [
            MSheetOption(value: 'image', label: 'Image'),
            MSheetOption(value: 'pdf', label: 'PDF'),
          ],
        );
      }),
    );
    await open(tester);
    expect(find.byType(MListGroup), findsOneWidget);
    expect(find.byType(OptionMark), findsNothing);
    expect(
      tester.getSemantics(find.text('PDF')),
      isSemantics(isButton: true, isInMutuallyExclusiveGroup: false),
    );
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(picked, 'pdf');
    semantics.dispose();
  });

  testWidgets('pointer sheets show the header icon without a disc', (
    tester,
  ) async {
    for (final (density, discs) in [
      (const MuiDensity.touch(), 1),
      (const MuiDensity.pointer(), 0),
    ]) {
      await tester.pumpWidget(
        MuiTestApp(
          density: density,
          home: MScaffold(
            body: Builder(
              builder: (context) => MButton(
                label: 'open',
                onPressed: () => MSheet.actions<int>(
                  context,
                  title: 'Share as',
                  icon: LucideIcons.share2,
                  options: const [MSheetOption(value: 1, label: 'PDF')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.share2), findsOneWidget);
      expect(find.byType(IconDisc), findsNWidgets(discs));
      await tester.tapAt(const Offset(4, 300));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('option leading replaces icon; icon remains the fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        (context) => MSheet.picker<int>(
          context,
          title: 'Options',
          options: const [
            MSheetOption(
              value: 1,
              label: 'Custom',
              icon: LucideIcons.sun,
              leading: SizedBox(
                key: ValueKey('leading'),
                width: 24,
                height: 24,
              ),
            ),
            MSheetOption(value: 2, label: 'Icon', icon: LucideIcons.moon),
          ],
        ),
      ),
    );
    await open(tester);
    expect(find.byKey(const ValueKey('leading')), findsOneWidget);
    expect(find.byIcon(LucideIcons.sun), findsNothing);
    expect(find.byIcon(LucideIcons.moon), findsOneWidget);
  });

  testWidgets(
    'notice renders header, hero, items and footer and returns action',
    (tester) async {
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MSheet.notice<String>(
            context,
            title: 'Notice',
            subtitle: 'Details',
            icon: LucideIcons.info,
            hero: const Text('Preview'),
            items: const [
              MNoticeItem(
                icon: LucideIcons.lock,
                title: 'Private',
                body: 'Only you',
              ),
              MNoticeItem(icon: LucideIcons.check, title: 'Ready'),
            ],
            footer: const Text('Footer'),
            actions: const [
              MAction(label: 'Continue', value: 'continued', isPrimary: true),
            ],
          );
        }),
      );
      await open(tester);
      for (final text in [
        'Notice',
        'Details',
        'Preview',
        'Private',
        'Only you',
        'Ready',
        'Footer',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.byType(MNoticeItem), findsNWidgets(2));
      expect(find.byIcon(LucideIcons.lock), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(result, 'continued');
    },
  );

  testWidgets(
    'notice without hero or footer renders optional body and dismisses',
    (tester) async {
      int? result = 7;
      await tester.pumpWidget(
        host((context) async {
          result = await MSheet.notice<int>(
            context,
            title: 'Notice',
            items: const [MNoticeItem(icon: LucideIcons.info, title: 'Item')],
            actions: const [MAction(label: 'Close')],
          );
        }),
      );
      await open(tester);
      expect(find.text('Item'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    },
  );
}
