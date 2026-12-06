import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/basic/icon_disc.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

void main() {
  Widget host(void Function(BuildContext context) onReady) {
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
      theme: _mui,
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

  Offset handleOf(WidgetTester tester) {
    final rect = tester.getRect(find.byType(MSheetScaffold<void>));
    return Offset(rect.center.dx, rect.top - 24);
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

    testWidgets('下拉能关闭（官方默认整卡可拖）', (tester) async {
      compact(tester);
      var closed = false;
      await tester.pumpWidget(
        host((context) async {
          await MSheet.show<void>(
            context,
            builder: (_) => const MSheetScaffold<void>(
              title: '可下拉',
              child: SizedBox(height: 200),
            ),
          );
          closed = true;
        }),
      );

      await open(tester);
      await tester.dragFrom(handleOf(tester), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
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
      'medium sheet keeps its form and completes once after resizing',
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
          }),
        );
        await open(tester);
        final card = find.byKey(const ValueKey('draft form'));
        expect(tester.getRect(card).center, const Offset(400, 308));
        expect(tester.getSize(card).width, 560);
        await tester.enterText(find.byType(MField), 'draft');
        for (final width in [360.0, 900.0]) {
          tester.view.physicalSize = Size(width, 600);
          await tester.pumpAndSettle();
          expect(tester.getRect(card).center, Offset(width / 2, 308));
          expect(find.text('draft'), findsOneWidget);
          expect(results, isEmpty);
        }
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(results, ['draft']);
      },
    );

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

    testWidgets('窄屏铺满宽度', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await openPlain(tester);
      final rect = tester.getRect(find.byType(MSheetScaffold<void>));
      expect(rect.left, 0);
      expect(rect.width, 360);
    });

    testWidgets('内容让开手势条', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      const inset = FakeViewPadding(bottom: 90);
      tester.view.padding = inset;
      tester.view.viewPadding = inset;
      addTearDown(tester.view.reset);

      await openPlain(tester);
      final rect = tester.getRect(find.byType(MSheetScaffold<void>));
      expect(rect.bottom, 770, reason: '弹窗自己压着安全区，内容要抬起来');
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
    testWidgets('路由名用「底部弹窗」而不是遮罩的「关闭」', (tester) async {
      compact(tester);
      final handle = tester.ensureSemantics();
      late MuiLocalizationsData localizations;
      await tester.pumpWidget(
        host((context) {
          localizations = context.muiL10n;
          MSheet.show<void>(
            context,
            builder: (_) => const MSheetScaffold<void>(
              title: '同步状态',
              child: SizedBox(height: 80),
            ),
          );
        }),
      );
      await open(tester);

      expect(find.bySemanticsLabel(localizations.bottomSheetLabel), findsOne);
      handle.dispose();
    });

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
          tester.widget<MSelectMark>(find.byType(MSelectMark)).enabled,
          enabled,
        );
        await tester.tap(label);
        expect(taps, enabled ? 1 : 0);
      });
    }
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

    testWidgets('选中项打对勾，未选中项不打', (tester) async {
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
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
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
        .widgetList<MSelectMark>(find.byType(MSelectMark))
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
    expect(
      group.color,
      tester.element(find.byType(MListGroup)).theme.colors.fillRaised,
    );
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
    expect(find.byType(MSelectMark), findsNothing);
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

  group('MField', () {
    Widget fieldHost(Widget child) => MuiTestApp(
      theme: _mui,
      locale: const Locale('zh'),
      home: MScaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    );

    testWidgets('有内容才出清除键，点了清空', (tester) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      final changes = <String>[];
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        fieldHost(
          MField(
            controller: controller,
            focusNode: focus,
            label: '服务器地址',
            onChanged: (value) {
              expect(controller.text, value);
              changes.add(value);
            },
          ),
        ),
      );

      expect(find.text('服务器地址'), findsOneWidget);
      expect(find.byIcon(LucideIcons.x), findsNothing);

      await tester.enterText(
        find.byType(EditableText),
        'https://dav.example.com',
      );
      await tester.pump();
      expect(find.byIcon(LucideIcons.x), findsOneWidget);
      controller.text = 'https://other.example.com';
      await tester.pump();

      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(changes, ['https://dav.example.com', '']);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.byIcon(LucideIcons.x), findsNothing);
    });

    for (final variant in MFieldVariant.values) {
      testWidgets(
        '$variant paints its fill and focus/error borders without moving text',
        (tester) async {
          final focus = FocusNode();
          addTearDown(focus.dispose);
          for (final error in [null, 'Required']) {
            await tester.pumpWidget(
              fieldHost(
                MField(variant: variant, focusNode: focus, errorText: error),
              ),
            );
            for (final focused in [false, true]) {
              if (focused) {
                focus.requestFocus();
              } else {
                focus.unfocus();
              }
              await tester.pumpAndSettle();
              final frame = find.byType(TextSelectionGestureDetector);
              final theme = tester.element(frame).theme;
              final editor = tester.getRect(find.byType(EditableText));
              if (variant == MFieldVariant.plain) {
                expect(tester.getRect(frame), editor);
                expect(
                  frame,
                  isNot(paints..rrect(color: theme.colors.fillStronger)),
                );
                expect(frame, isNot(paints..drrect()));
              } else {
                expect(editor.left, greaterThan(tester.getRect(frame).left));
                expect(frame, paints..rrect(color: theme.colors.fillStronger));
                if (error != null || focused) {
                  expect(
                    frame,
                    paints..drrect(
                      color: error == null
                          ? theme.colors.focus
                          : theme.colors.danger.border,
                    ),
                  );
                } else {
                  expect(frame, isNot(paints..drrect()));
                }
              }
            }
          }
        },
      );
    }

    testWidgets('showClear: false 收起清除键但留下密码眼睛', (tester) async {
      final controller = TextEditingController(text: '255');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(MField(controller: controller, showClear: false)),
      );
      expect(find.byIcon(LucideIcons.x), findsNothing);

      await tester.pumpWidget(
        fieldHost(
          MField(controller: controller, showClear: false, obscureText: true),
        ),
      );
      expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
    });

    testWidgets('清除键补发一次 onChanged', (tester) async {
      final controller = TextEditingController(text: 'moodiary');
      addTearDown(controller.dispose);
      final seen = <String>[];
      await tester.pumpWidget(
        fieldHost(MField(controller: controller, onChanged: seen.add)),
      );

      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(seen, ['']);
    });

    testWidgets('密码框给眼睛不给清除键，点了切换明文', (tester) async {
      final controller = TextEditingController(text: 'secret');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(
          MField(controller: controller, label: '密码', obscureText: true),
        ),
      );

      expect(find.byIcon(LucideIcons.x), findsNothing);
      expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
      final input = find.byType(EditableText);
      expect(
        tester.getSemantics(input),
        isSemantics(isObscured: true, value: '••••••'),
      );

      await tester.tap(find.byIcon(LucideIcons.eyeOff));
      await tester.pump();
      expect(
        tester.getSemantics(input),
        isSemantics(isObscured: false, value: 'secret'),
      );
    });

    testWidgets('expands 撑满父级高度，且从顶部起排', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(
          SizedBox(
            height: 300,
            child: MField(
              controller: controller,
              maxLines: null,
              expands: true,
              variant: MFieldVariant.plain,
              showClear: false,
            ),
          ),
        ),
      );

      final render = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      expect(
        render.getLocalRectForCaret(const TextPosition(offset: 0)).center.dy,
        lessThan(render.preferredLineHeight),
      );
      expect(tester.getSize(find.byType(EditableText)).height, 300);
    });

    testWidgets('maxLines: null 不限行数但不撑满', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(MField(controller: controller, maxLines: null)),
      );
      final input = find.byType(EditableText);
      final lineHeight = tester
          .state<EditableTextState>(input)
          .renderEditable
          .preferredLineHeight;
      expect(tester.getSize(input).height, closeTo(lineHeight, 1));
      await tester.enterText(input, List.filled(8, '日记').join('\n'));
      await tester.pump();
      expect(tester.getSize(input).height, closeTo(lineHeight * 8, 1));
    });

    testWidgets('密码框即使开了 expands 也不多行', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(
          SizedBox(
            height: 200,
            child: MField(
              controller: controller,
              maxLines: null,
              expands: true,
              obscureText: true,
            ),
          ),
        ),
      );
      final input = find.byType(EditableText);
      await tester.enterText(input, 'a' * 200);
      await tester.pumpAndSettle();
      final render = tester.state<EditableTextState>(input).renderEditable;
      expect(
        tester.getSize(input).height,
        closeTo(render.preferredLineHeight, 1),
      );
      expect(render.offset.pixels, greaterThan(0));
      expect(
        tester.getSemantics(input),
        isSemantics(isMultiline: false, isObscured: true),
      );
    });

    testWidgets('禁用时尾部槽位一并消失', (tester) async {
      final controller = TextEditingController(text: 'moodiary');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        fieldHost(MField(controller: controller, label: '用户名', enabled: false)),
      );
      expect(find.byIcon(LucideIcons.x), findsNothing);
    });
  });
}
