import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

void main() {
  for (final dismissible in [true, false]) {
    testWidgets(
      'command-period honors MAlert barrierDismissible=$dismissible',
      (tester) async {
        await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
        MAlert.confirm(
          tester.element(find.text('Anchor')),
          title: 'Confirm?',
          barrierDismissible: dismissible,
        );
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.period);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
        expect(
          find.text('Confirm?'),
          dismissible ? findsNothing : findsOneWidget,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  }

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

  Color backgroundOf(WidgetTester tester, String label) {
    final ink = find
        .ancestor(of: find.text(label), matching: find.byType(MInkWell))
        .first;
    return tester
        .widget<ColoredBox>(
          find.descendant(of: ink, matching: find.byType(ColoredBox)),
        )
        .color;
  }

  testWidgets('progress can finish before its first frame', (tester) async {
    late MProgressHandle<int> handle;
    var starts = 0;
    await tester.pumpWidget(
      host((context) {
        handle = MAlert.progress(
          context,
          title: 'busy',
          onShown: () => starts++,
        );
        handle.close(1);
        handle.close(2);
      }),
    );
    await open(tester);
    expect(await handle.result, 1);
    expect(starts, 0);
    expect(find.text('busy'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('progress starts once after layout and can update immediately', (
    tester,
  ) async {
    late MProgressHandle<void> handle;
    var starts = 0;
    await tester.pumpWidget(
      host((context) {
        handle = MAlert.progress<void>(
          context,
          title: 'Working',
          onShown: () {
            starts++;
            expect(tester.getSize(find.text('Working')).width, greaterThan(0));
            handle.update(value: .5, label: 'Halfway');
          },
        );
      }),
    );
    await open(tester);
    expect(find.text('Halfway'), findsOneWidget);
    expect(starts, 1);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Working'), findsOneWidget);
    handle.close();
    await tester.pumpAndSettle();
  });

  testWidgets('root alert and popover paint the local dark surface', (
    tester,
  ) async {
    final dark = buildMuiTheme(brightness: .dark);
    await tester.pumpWidget(
      MuiTestApp(
        home: Navigator(
          onGenerateRoute: (_) => MPageRoute<void>(
            builder: (_) => MuiTheme(
              data: dark,
              child: const Center(child: Text('trigger')),
            ),
          ),
        ),
      ),
    );
    final trigger = tester.element(find.text('trigger'));
    final root = Navigator.of(trigger, rootNavigator: true);
    for (final alert in [true, false]) {
      final result = alert
          ? MAlert.show<void>(trigger, title: 'content', actions: const [])
          : MPopover.show<void>(
              trigger,
              rootNavigator: true,
              anchor: .widget(trigger),
              builder: (_) => const Text('content'),
            );
      await tester.pumpAndSettle();
      final content = tester.element(find.text('content'));
      expect(ModalRoute.of(content)!.navigator, same(root));
      expect(content.theme.brightness, dark.brightness);
      expect(MSurface.backgroundColorOf(content), dark.colors.raised);
      root.pop();
      await tester.pumpAndSettle();
      await result;
    }
  });

  group('MAlert.confirm', () {
    testWidgets('确认返回 true，取消返回 false', (tester) async {
      bool? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.confirm(
            context,
            title: '清空回收站？',
            message: '将永久删除 24 条日记。',
            confirmLabel: '清空',
          );
        }),
      );

      await open(tester);
      expect(find.text('清空回收站？'), findsOneWidget);
      expect(find.text('将永久删除 24 条日记。'), findsOneWidget);

      await tester.tap(find.text('清空'));
      await tester.pumpAndSettle();
      expect(result, isTrue);

      await open(tester);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });

    testWidgets('点遮罩关闭也返回 false', (tester) async {
      bool? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.confirm(context, title: '要继续吗？');
        }),
      );

      await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(result, isFalse);
    });

    testWidgets('isDestructive 用 error 色并自动补警告图标', (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.confirm(
            context,
            title: '彻底删除？',
            confirmLabel: '删除',
            isDestructive: true,
          ),
        ),
      );
      await open(tester);

      expect(find.byIcon(LucideIcons.triangleAlert), findsOneWidget);
      expect(backgroundOf(tester, '删除'), _mui.colors.danger.solid);
      expect(backgroundOf(tester, '取消'), _mui.colors.fill);
    });

    testWidgets('cancel button stays neutral even with a red accent', (
      tester,
    ) async {
      final redTheme = buildMuiTheme(
        brightness: Brightness.light,
        accent: MuiAccent.red,
      );
      await tester.pumpWidget(
        MuiTestApp(
          theme: redTheme,
          locale: const Locale('zh'),
          home: MScaffold(
            body: Builder(
              builder: (context) => Center(
                child: MButton(
                  variant: .plain,
                  label: 'open',
                  onPressed: () => MAlert.confirm(context, title: '确认操作？'),
                ),
              ),
            ),
          ),
        ),
      );
      await open(tester);
      expect(backgroundOf(tester, '取消'), redTheme.colors.fill);
      expect(
        tester.widget<Text>(find.text('取消')).style?.color,
        redTheme.colors.text,
      );
      expect(backgroundOf(tester, '确认'), redTheme.colors.accent);
    });

    testWidgets('非破坏性确认用 primary 色且不加图标', (tester) async {
      await tester.pumpWidget(
        host(
          (context) =>
              MAlert.confirm(context, title: '数据修复', confirmLabel: '开始修复'),
        ),
      );
      await open(tester);

      expect(find.byIcon(LucideIcons.triangleAlert), findsNothing);
      expect(backgroundOf(tester, '开始修复'), _mui.colors.accent);
    });

    testWidgets('barrierDismissible: false 时点遮罩不关闭', (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.confirm(
            context,
            title: '加密云端已有数据',
            barrierDismissible: false,
          ),
        ),
      );

      await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('加密云端已有数据'), findsOneWidget);
    });
  });

  group('MAlert acknowledgeLabel', () {
    bool enabledOf(WidgetTester tester, String label) =>
        tester.getSemantics(find.text(label)).flagsCollection.isEnabled ==
        .isTrue;

    testWidgets('未勾选时确认禁用，勾选后才可确认', (tester) async {
      bool? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.confirm(
            context,
            title: '放弃旧数据？',
            confirmLabel: '放弃',
            isDestructive: true,
            acknowledgeLabel: '我了解',
          );
        }),
      );
      await open(tester);

      expect(find.byType(MSelectMark), findsOneWidget);
      expect(enabledOf(tester, '放弃'), isFalse);
      expect(enabledOf(tester, '取消'), isTrue);

      await tester.tap(find.text('放弃'));
      await tester.pumpAndSettle();
      expect(find.text('放弃旧数据？'), findsOneWidget);

      await tester.tap(find.text('我了解'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<MSelectMark>(find.byType(MSelectMark)).selected,
        isTrue,
      );
      expect(enabledOf(tester, '放弃'), isTrue);

      await tester.tap(find.text('我了解'));
      await tester.pumpAndSettle();
      expect(enabledOf(tester, '放弃'), isFalse);

      await tester.tap(find.text('我了解'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });

    testWidgets('不给 acknowledgeLabel 时没有勾选行', (tester) async {
      await tester.pumpWidget(
        host(
          (context) =>
              MAlert.confirm(context, title: '删除？', confirmLabel: '删除'),
        ),
      );
      await open(tester);

      expect(find.byType(MSelectMark), findsNothing);
      expect(enabledOf(tester, '删除'), isTrue);
    });

    testWidgets('勾选状态通过语义暴露', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          (context) =>
              MAlert.confirm(context, title: '放弃？', acknowledgeLabel: '我了解'),
        ),
      );
      await open(tester);

      expect(
        tester.getSemantics(find.text('我了解')),
        isSemantics(
          label: '我了解',
          hasCheckedState: true,
          isChecked: false,
          hasTapAction: true,
          isButton: false,
        ),
      );
      handle.dispose();
    });
  });

  group('MAlert.prompt', () {
    testWidgets('返回输入值，取消返回 null', (tester) async {
      String? result = 'sentinel';
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.prompt(context, title: '新建分类');
        }),
      );

      await open(tester);
      await tester.enterText(find.byType(EditableText), '  旅行  ');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(result, '旅行', reason: 'trim 默认开');

      await open(tester);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('trim: false 保留原样（密码场景）', (tester) async {
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.prompt(
            context,
            title: '加密密码',
            obscureText: true,
            trim: false,
          );
        }),
      );

      await open(tester);
      await tester.enterText(find.byType(EditableText), ' pw ');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(result, ' pw ');
    });

    testWidgets('onSubmit 失败保留弹窗与已输入内容，成功才关闭', (tester) async {
      String? result;
      var attempts = 0;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.prompt(
            context,
            title: '远端备份已加密',
            obscureText: true,
            trim: false,
            onSubmit: (value) async {
              attempts++;
              return value == 'right' ? null : '密码不正确，无法解密远端数据';
            },
          );
        }),
      );

      await open(tester);
      await tester.enterText(find.byType(EditableText), 'wrong');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(attempts, 1);
      expect(find.text('密码不正确，无法解密远端数据'), findsOneWidget);
      expect(find.text('远端备份已加密'), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'wrong',
        reason: '失败后已输入内容要留住',
      );

      await tester.enterText(find.byType(EditableText), 'right');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(result, 'right');
      expect(find.text('远端备份已加密'), findsNothing);
    });

    testWidgets('onSubmit 执行期间确认键转圈、取消键禁用', (tester) async {
      final gate = Completer<String?>();
      await tester.pumpWidget(
        host(
          (context) => MAlert.prompt(
            context,
            title: '验证中',
            onSubmit: (_) => gate.future,
          ),
        ),
      );

      await open(tester);
      await tester.enterText(find.byType(EditableText), 'x');
      await tester.tap(find.text('确认'));
      await tester.pump();

      expect(find.byType(MSpinner), findsOneWidget);
      expect(
        tester.getSemantics(find.text('取消')).flagsCollection.isEnabled ==
            .isFalse,
        isTrue,
      );

      gate.complete(null);
      await tester.pumpAndSettle();
      expect(find.text('验证中'), findsNothing);
    });

    testWidgets('数字键盘与 formatter 透传', (tester) async {
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.prompt(
            context,
            title: '生成数量',
            hintText: '1–500',
            keyboardType: .number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              final n = int.tryParse(value);
              if (n == null || n < 1 || n > 500) return '数量需在 1–500 之间';
              return null;
            },
          );
        }),
      );

      await open(tester);
      await tester.enterText(find.byType(EditableText), '12a3');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(result, '123', reason: 'digitsOnly 生效');
    });

    testWidgets('校验不通过时弹窗留在原地，错误随重新提交刷新', (tester) async {
      var resolved = false;
      await tester.pumpWidget(
        host((context) async {
          await MAlert.prompt(
            context,
            title: '生成数量',
            validator: (value) => int.tryParse(value) == null ? '请输入数字' : null,
          );
          resolved = true;
        }),
      );

      await open(tester);
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(find.text('请输入数字'), findsOneWidget);
      expect(find.text('生成数量'), findsOneWidget);
      expect(resolved, isFalse);

      await tester.enterText(find.byType(EditableText), '7');
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(find.text('生成数量'), findsNothing);
      expect(resolved, isTrue);
    });
  });

  group('MAlert.notice', () {
    testWidgets('只有一颗按钮，点了就关', (tester) async {
      var closed = false;
      await tester.pumpWidget(
        host((context) async {
          await MAlert.notice(
            context,
            title: '修复完成',
            message: '共扫描 128 篇日记。\n修复 6 篇：\n· 卡片预览 4 篇',
            closeLabel: '好',
          );
          closed = true;
        }),
      );

      await open(tester);
      expect(
        find.semantics.byPredicate((node) => node.flagsCollection.isButton),
        findsOne,
      );

      await tester.tap(find.text('好'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(find.text('修复完成'), findsNothing);
    });
  });

  group('按钮排布', () {
    Future<void> pumpActions(
      WidgetTester tester,
      List<MAction<int>> actions, {
      MActionsLayout layout = .auto,
    }) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.show<int>(
            context,
            title: '排布',
            actions: actions,
            actionsLayout: layout,
          ),
        ),
      );
      await open(tester);
    }

    testWidgets('两个短标签横排：取消在左、主操作在右', (tester) async {
      await pumpActions(tester, const [
        MAction(label: '取消', value: 0),
        MAction(label: '删除', value: 1, isDestructive: true),
      ]);

      final cancel = tester.getCenter(find.text('取消'));
      final confirm = tester.getCenter(find.text('删除'));
      expect(cancel.dx, lessThan(confirm.dx));
      expect(cancel.dy, closeTo(confirm.dy, 0.5));
    });

    testWidgets('layout: vertical 竖排且反序：主操作在上、次操作在下', (tester) async {
      await pumpActions(tester, const [
        MAction(label: '清除压测数据', value: 1, isDestructive: true),
        MAction(label: '生成', value: 2, isPrimary: true),
      ], layout: .vertical);

      final generate = tester.getCenter(find.text('生成'));
      final clear = tester.getCenter(find.text('清除压测数据'));
      expect(generate.dy, lessThan(clear.dy));
      expect(generate.dx, closeTo(clear.dx, 0.5));
    });

    testWidgets('两个长标签放不下时自动竖排', (tester) async {
      await pumpActions(tester, const [
        MAction(label: '我再想想，先不要动我的数据', value: 0),
        MAction(label: '我确认要永久删除全部内容', value: 1, isDestructive: true),
      ]);

      final cancel = tester.getCenter(find.text('我再想想，先不要动我的数据'));
      final confirm = tester.getCenter(find.text('我确认要永久删除全部内容'));
      expect(confirm.dy, lessThan(cancel.dy), reason: '竖排时主操作在上');
    });

    testWidgets('layout: horizontal 可以强制横排', (tester) async {
      await pumpActions(tester, const [
        MAction(label: '我再想想，先不要动我的数据', value: 0),
        MAction(label: '我确认要永久删除全部内容', value: 1),
      ], layout: .horizontal);

      final cancel = tester.getCenter(find.text('我再想想，先不要动我的数据'));
      final confirm = tester.getCenter(find.text('我确认要永久删除全部内容'));
      expect(cancel.dy, closeTo(confirm.dy, 0.5));
    });

    testWidgets('enabled: false 的动作不可点', (tester) async {
      await pumpActions(tester, const [
        MAction(label: '取消', value: 0),
        MAction(label: '删除', value: 1, enabled: false),
      ]);

      expect(
        tester.getSemantics(find.text('删除')).flagsCollection.isEnabled ==
            .isFalse,
        isTrue,
      );
    });
  });

  group('MAlert.show', () {
    testWidgets('返回被点动作的 value', (tester) async {
      int? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.show<int>(
            context,
            title: '选一个',
            actions: const [
              MAction(label: '取消', value: 0),
              MAction(label: '继续', value: 42, isPrimary: true),
            ],
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('继续'));
      await tester.pumpAndSettle();
      expect(result, 42);
    });

    testWidgets('onIntercept 返回 false 时不关闭', (tester) async {
      var taps = 0;
      var closed = false;
      await tester.pumpWidget(
        host((context) async {
          await MAlert.show<bool>(
            context,
            title: '新建分类',
            content: const Text('色板占位'),
            actions: [
              const MAction(label: '取消', value: false),
              MAction(
                label: '确认',
                value: true,
                isPrimary: true,
                onIntercept: () => ++taps > 1,
              ),
            ],
          );
          closed = true;
        }),
      );

      await open(tester);
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(find.text('新建分类'), findsOneWidget, reason: '第一次被拦下');
      expect(closed, isFalse);

      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
      expect(taps, 2);
    });

    testWidgets('一句话正文居中，分段长文左对齐', (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.show<void>(
            context,
            title: '导入本地备份',
            message: '· 同名条目按修改时间取新\n· 远端不存在的条目会被补齐\n· 本地多出的条目保持不变',
            actions: const [MAction(label: '取消')],
          ),
        ),
      );
      await open(tester);
      expect(
        tester.widget<Text>(find.textContaining('同名条目')).textAlign,
        TextAlign.start,
      );

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        host(
          (context) => MAlert.show<void>(
            context,
            title: '清空日志',
            message: '操作不可恢复。',
            actions: const [MAction(label: '取消')],
          ),
        ),
      );
      await open(tester);
      expect(
        tester.widget<Text>(find.text('操作不可恢复。')).textAlign,
        TextAlign.center,
      );
    });

    testWidgets('content 被渲染在正文下方', (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.show<void>(
            context,
            title: '新建分类',
            message: '分类只影响筛选。',
            content: const Text('色板占位'),
            actions: const [MAction(label: '取消')],
          ),
        ),
      );

      await open(tester);
      final message = tester.getCenter(find.text('分类只影响筛选。'));
      final content = tester.getCenter(find.text('色板占位'));
      expect(message.dy, lessThan(content.dy));
    });
  });

  group('MAction.onSubmit', () {
    testWidgets('等待期间转圈、其它键禁用、遮罩挡住；true 关闭并返回 value', (tester) async {
      final gate = Completer<bool>();
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.show<String>(
            context,
            title: '新建地点',
            actions: [
              const MAction(label: '取消', value: 'cancel'),
              MAction(
                label: '确定',
                value: 'ok',
                isPrimary: true,
                onSubmit: () => gate.future,
              ),
            ],
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('确定'));
      await tester.pump();
      expect(find.text('确定'), findsNothing);
      expect(find.byType(MSpinner), findsOneWidget);
      expect(
        tester.getSemantics(find.text('取消')).flagsCollection.isEnabled ==
            .isFalse,
        isTrue,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('新建地点'), findsOneWidget);

      gate.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('新建地点'), findsNothing);
      expect(result, 'ok');
    });

    testWidgets('false 留住弹层并恢复按钮', (tester) async {
      String? result;
      await tester.pumpWidget(
        host((context) async {
          result = await MAlert.show<String>(
            context,
            title: '新建地点',
            actions: [
              const MAction(label: '取消', value: 'cancel'),
              MAction(
                label: '确定',
                value: 'ok',
                isPrimary: true,
                onSubmit: () async => false,
              ),
            ],
          );
        }),
      );

      await open(tester);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(find.text('新建地点'), findsOneWidget);
      expect(find.text('确定'), findsOneWidget);
      expect(find.byType(MSpinner), findsNothing);
      expect(result, isNull);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(result, 'cancel');
    });
  });

  testWidgets('reduced motion zeroes alert route and IME inset animations', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MuiTestApp(disableAnimations: true, home: Text('Anchor')),
    );
    final result = MAlert.confirm(
      tester.element(find.text('Anchor')),
      title: 'Instant',
    );
    await tester.pump();
    final route = ModalRoute.of(tester.element(find.text('Instant')))!;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(route.animation!.status, AnimationStatus.completed);

    final surface = find.byType(MSurface).last;
    final before = tester.getCenter(surface);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await tester.pump();
    expect(tester.getCenter(surface), before - const Offset(0, 100));
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    expect(tester.getCenter(surface), before);

    Navigator.pop(tester.element(find.text('Instant')), true);
    await tester.pump();
    expect(await result, isTrue);
    expect(find.text('Instant'), findsNothing);
  });

  testWidgets('prompt field and acknowledge row follow MuiDensity sizing', (
    tester,
  ) async {
    for (final (density, expectedHeight, expectedStartAligned) in [
      (const MuiDensity.touch(), 48.0, false),
      (const MuiDensity.pointer(), 32.0, true),
    ]) {
      await tester.pumpWidget(
        MuiTestApp(density: density, home: const Text('Anchor')),
      );
      final anchor = tester.element(find.text('Anchor'));
      final prompt = MAlert.prompt(anchor, title: 'Name');
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(MField)).height, expectedHeight);
      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await prompt;

      final confirm = MAlert.confirm(
        anchor,
        title: 'Reset?',
        acknowledgeLabel: 'I understand',
      );
      await tester.pumpAndSettle();
      final row = find.ancestor(
        of: find.text('I understand'),
        matching: find.byType(MInkWell),
      );
      final surface = tester.getRect(find.byType(MSurface).last);
      final rowRect = tester.getRect(row);
      expect(rowRect.height, expectedHeight);
      if (expectedStartAligned) {
        expect(rowRect.left - surface.left, closeTo(16, 1));
      } else {
        expect(rowRect.center.dx, closeTo(surface.center.dx, 1));
      }
      Navigator.pop(anchor, false);
      await tester.pumpAndSettle();
      await confirm;
    }
  });

  testWidgets('alert with no enabled actions opens cleanly without throwing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(density: MuiDensity.pointer(), home: Text('Anchor')),
    );
    final anchor = tester.element(find.text('Anchor'));
    final shown = MAlert.show<void>(
      anchor,
      title: 'Locked',
      actions: const [MAction(label: 'Blocked', enabled: false)],
    );
    await tester.pumpAndSettle();
    expect(find.text('Locked'), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.pop(anchor);
    await tester.pumpAndSettle();
    await shown;
  });

  testWidgets(
    'trailing action bar stretches stacked buttons on vertical fallback',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(density: MuiDensity.pointer(), home: Text('Anchor')),
      );
      final anchor = tester.element(find.text('Anchor'));
      final shown = MAlert.show<void>(
        anchor,
        title: 'Long actions',
        actions: const [
          MAction(
            label: 'Cancel and keep all local drafts untouched',
            role: .cancel,
          ),
          MAction(
            label: 'Replace every synced diary entry right now',
            role: .confirm,
            isPrimary: true,
          ),
        ],
      );
      await tester.pumpAndSettle();
      final buttons = find.byType(MActionButton<void>);
      final first = tester.getRect(buttons.at(0));
      final second = tester.getRect(buttons.at(1));
      expect(first.left, closeTo(second.left, 0.5));
      expect(first.right, closeTo(second.right, 0.5));
      expect(first.width, closeTo(400 - 32, 1));
      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await shown;
    },
  );

  testWidgets('tapping blank dialog padding does not dismiss modal', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MuiTestApp(density: MuiDensity.pointer(), home: Text('Anchor')),
    );
    final anchor = tester.element(find.text('Anchor'));
    final shown = MAlert.show<void>(
      anchor,
      title: 'Stay open',
      actions: const [MAction(label: 'OK', role: .confirm, isPrimary: true)],
    );
    await tester.pumpAndSettle();
    final surface = tester.getRect(find.byType(MSurface).last);
    await tester.tapAt(surface.topLeft + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Stay open'), findsOneWidget);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Stay open'), findsNothing);
    await shown;
  });

  for (final platform in [
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  ]) {
    testWidgets(
      'destructive confirm on $platform preserves focus and action identity',
      (tester) async {
        final trigger = FocusNode();
        addTearDown(trigger.dispose);
        bool? result;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            platform: platform,
            home: MScaffold(
              body: Builder(
                builder: (context) => MInkWell(
                  autofocus: true,
                  focusNode: trigger,
                  onTap: () async {
                    result = await MAlert.confirm(
                      context,
                      title: 'Delete file?',
                      cancelLabel: 'Cancel',
                      confirmLabel: 'Delete',
                      isDestructive: true,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        final cancel = find.text('Cancel');
        expect(
          tester.getCenter(find.text('Delete')).dx <
              tester.getCenter(cancel).dx,
          platform == TargetPlatform.windows,
        );
        expect(Focus.of(tester.element(cancel)).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text('Delete'))).hasPrimaryFocus,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(Focus.of(tester.element(cancel)).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(result, isFalse);
        expect(trigger.hasPrimaryFocus, isTrue);
      },
    );
  }

  testWidgets(
    'Windows 2-action alert aligns visual order, Tab order and returned value',
    (tester) async {
      String? result;
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          platform: TargetPlatform.windows,
          home: MScaffold(
            body: Builder(
              builder: (context) => MButton(
                label: 'Open',
                onPressed: () async {
                  result = await MAlert.show<String>(
                    context,
                    title: 'Unsaved changes',
                    actions: const [
                      MAction(label: 'Cancel', role: .cancel, value: 'cancel'),
                      MAction(
                        label: 'Save',
                        role: .confirm,
                        value: 'save',
                        isPrimary: true,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      final saveX = tester.getCenter(find.text('Save')).dx;
      final cancelX = tester.getCenter(find.text('Cancel')).dx;
      expect(saveX, lessThan(cancelX));

      expect(focused('Save'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Cancel'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Save'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Cancel'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(result, 'cancel');
    },
  );

  for (final density in const [MuiDensity.pointer(), MuiDensity.touch()]) {
    testWidgets(
      'a field in a ${density.mode.name} alert keeps focus over its actions',
      (tester) async {
        await tester.pumpWidget(
          MuiTestApp(
            density: density,
            home: const MScaffold(body: Text('Page')),
          ),
        );
        final context = tester.element(find.text('Page'));
        MAlert.show<bool>(
          context,
          content: const MField(autofocus: true),
          actions: const [
            MAction(role: .cancel, label: 'Cancel', value: false),
            MAction(role: .confirm, label: 'OK', value: true),
          ],
        ).ignore();
        await tester.pumpAndSettle();
        final field = tester.widget<EditableText>(find.byType(EditableText));
        expect(field.focusNode.hasPrimaryFocus, isTrue);
        Navigator.of(context).pop();
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'touch-density confirmation keeps stable geometry and works with mouse and keyboard',
    (tester) async {
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.touch(),
          platform: TargetPlatform.macOS,
          home: MScaffold(body: Text('Page')),
        ),
      );
      final page = tester.element(find.text('Page'));
      final first = MAlert.confirm(
        page,
        title: 'Sure?',
        cancelLabel: 'Cancel',
        confirmLabel: 'OK',
      );
      await tester.pumpAndSettle();

      Finder surface() => find
          .ancestor(of: find.text('Sure?'), matching: find.byType(MSurface))
          .first;
      bool focused(String label) =>
          Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

      final initialRect = tester.getRect(surface());
      expect(focused('OK'), isTrue);
      expect(
        MInputScope.focusVisibleOf(tester.element(find.text('OK'))),
        isFalse,
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 10));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('OK')));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface()), initialRect);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('Cancel'), isTrue);
      expect(
        MInputScope.focusVisibleOf(tester.element(find.text('Cancel'))),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focused('OK'), isTrue);
      expect(tester.getRect(surface()), initialRect);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(await first, isTrue);

      final second = MAlert.confirm(
        page,
        title: 'Sure?',
        cancelLabel: 'Cancel',
        confirmLabel: 'OK',
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(surface()), initialRect);
      await tester.tap(find.text('Cancel'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(await second, isFalse);
    },
  );

  testWidgets('primary action uses the primary hover fill when pressed', (
    tester,
  ) async {
    final theme = buildMuiTheme(brightness: .light, accent: MuiAccent.red);
    await tester.pumpWidget(
      MuiTestApp(
        theme: theme,
        home: Center(
          child: MActionButton<void>(
            action: const MAction(label: 'Confirm', isPrimary: true),
            textStyle: null,
            height: 40,
            busy: false,
            enabled: true,
            onTap: () {},
          ),
        ),
      ),
    );
    final button = find.byType(MActionButton<void>);
    final label = find.text('Confirm');
    final touch = await tester.startGesture(tester.getCenter(label));
    await tester.pumpAndSettle();
    final background = backgroundOf(tester, 'Confirm');
    final foreground = tester
        .widget<RichText>(
          find.descendant(of: label, matching: find.byType(RichText)),
        )
        .text
        .style!
        .color!;
    final overlay = tester
        .widget<MInkWell>(
          find.descendant(of: button, matching: find.byType(MInkWell)),
        )
        .overlayColor;
    expect(overlay, isNull);
    expect(background, theme.colors.accentPressed);
    expect(foreground, theme.colors.onAccent);
    await touch.up();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'async MAction.onSubmit removes its own route without popping a covering route',
    (tester) async {
      final gate = Completer<bool>();
      int? result;
      late BuildContext rootContext;
      await tester.pumpWidget(
        host((context) async {
          rootContext = context;
          result = await MAlert.show<int>(
            context,
            title: 'Save',
            actions: [
              const MAction(label: 'Cancel', value: 0, role: .cancel),
              MAction(
                label: 'Confirm',
                value: 42,
                role: .confirm,
                isPrimary: true,
                onSubmit: () => gate.future,
              ),
            ],
          );
        }),
      );
      await open(tester);
      await tester.tap(find.text('Confirm'));
      await tester.pump();

      Navigator.of(rootContext, rootNavigator: true).push<void>(
        MPageRoute(
          builder: (_) => const MScaffold(body: Center(child: Text('Lock'))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lock'), findsOneWidget);

      gate.complete(true);
      await tester.pumpAndSettle();

      expect(result, 42);
      expect(find.text('Lock'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
    },
  );

  testWidgets(
    'async MAlert.prompt onSubmit removes its own route without popping a covering route',
    (tester) async {
      final gate = Completer<String?>();
      String? result;
      late BuildContext rootContext;
      await tester.pumpWidget(
        host((context) async {
          rootContext = context;
          result = await MAlert.prompt(
            context,
            title: 'Verify',
            initialValue: 'secret',
            onSubmit: (_) => gate.future,
          );
        }),
      );
      await open(tester);
      await tester.tap(find.text('确认'));
      await tester.pump();

      Navigator.of(rootContext, rootNavigator: true).push<void>(
        MPageRoute(
          builder: (_) => const MScaffold(body: Center(child: Text('Lock'))),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lock'), findsOneWidget);

      gate.complete(null);
      await tester.pumpAndSettle();

      expect(result, 'secret');
      expect(find.text('Lock'), findsOneWidget);
      expect(find.text('Verify'), findsNothing);
    },
  );

  testWidgets(
    'touch alert buttons sit at 12px inset with concentric 12px corners',
    (tester) async {
      await tester.pumpWidget(
        host(
          (context) => MAlert.confirm(
            context,
            title: 'Save changes?',
            message: 'Keep your draft before leaving.',
          ),
        ),
      );
      await open(tester);
      final dialogClip = tester.widget<ClipRSuperellipse>(
        find
            .ancestor(
              of: find.text('Save changes?'),
              matching: find.byType(ClipRSuperellipse),
            )
            .first,
      );
      expect(dialogClip.borderRadius, BorderRadius.circular(24));

      final dialogRect = tester.getRect(
        find
            .ancestor(
              of: find.text('Save changes?'),
              matching: find.byType(MSurface),
            )
            .first,
      );
      final buttons = find.byType(MActionButton<bool>);
      expect(buttons, findsNWidgets(2));
      final leftRect = tester.getRect(buttons.first);
      final rightRect = tester.getRect(buttons.last);
      expect(leftRect.left - dialogRect.left, 12);
      expect(dialogRect.right - rightRect.right, 12);
      expect(dialogRect.bottom - leftRect.bottom, 12);

      for (final button in tester.widgetList<MActionButton<bool>>(buttons)) {
        expect(button.borderRadius, BorderRadius.circular(12));
      }
      final ink = tester.widget<MInkWell>(
        find.descendant(of: buttons.first, matching: find.byType(MInkWell)),
      );
      expect(ink.borderRadius, BorderRadius.circular(12));
    },
  );

  group('showCloseButton and action limit', () {
    testWidgets('actions.length > 2 throws AssertionError', (tester) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      final anchor = tester.element(find.text('Anchor'));
      expect(
        () => MAlert.show<int>(
          anchor,
          title: 'Too many',
          actions: const [
            MAction(label: 'One', value: 1),
            MAction(label: 'Two', value: 2),
            MAction(label: 'Three', value: 3),
          ],
        ),
        throwsAssertionError,
      );
    });

    for (final density in const [MuiDensity.touch(), MuiDensity.pointer()]) {
      testWidgets(
        'showCloseButton renders x button and dismisses with null in ${density.mode.name} density',
        (tester) async {
          String? result = 'sentinel';
          await tester.pumpWidget(
            MuiTestApp(
              density: density,
              home: const MScaffold(body: Text('Anchor')),
            ),
          );
          final anchor = tester.element(find.text('Anchor'));
          final future = MAlert.show<String>(
            anchor,
            title: 'Unsaved changes that are long enough to test clearance',
            message: 'Save before closing?',
            showCloseButton: true,
            actions: const [
              MAction(label: 'Discard', value: 'discard', isDestructive: true),
              MAction(
                label: 'Save',
                value: 'save',
                role: .confirm,
                isPrimary: true,
              ),
            ],
          ).then((value) => result = value);
          await tester.pumpAndSettle();

          final closeIcon = find.byIcon(LucideIcons.x);
          expect(closeIcon, findsOneWidget);

          final closeButton = find.ancestor(
            of: closeIcon,
            matching: find.byType(MIconButton),
          );
          expect(closeButton, findsOneWidget);
          expect(
            tester.widget<MIconButton>(closeButton).tooltip,
            anchor.muiL10n.close,
          );

          final surfaceRect = tester.getRect(
            find
                .ancestor(
                  of: find.textContaining('Unsaved changes'),
                  matching: find.byType(MSurface),
                )
                .first,
          );
          final titleRect = tester.getRect(
            find.textContaining('Unsaved changes'),
          );
          final closeIconRect = tester.getRect(closeIcon);
          expect(titleRect.right, lessThanOrEqualTo(closeIconRect.left));
          if (density.mode == MuiDensityMode.touch) {
            expect(
              titleRect.left - surfaceRect.left,
              closeTo(surfaceRect.right - titleRect.right, 0.5),
            );
          }

          await tester.tap(closeButton);
          await tester.pumpAndSettle();
          await future;
          expect(result, isNull);
          expect(find.textContaining('Unsaved changes'), findsNothing);
        },
      );
    }

    testWidgets('showCloseButton works without a title in pointer density', (
      tester,
    ) async {
      String? result = 'sentinel';
      await tester.pumpWidget(
        const MuiTestApp(
          density: MuiDensity.pointer(),
          home: MScaffold(body: Text('Anchor')),
        ),
      );
      final anchor = tester.element(find.text('Anchor'));
      final future = MAlert.show<String>(
        anchor,
        message: 'Titleless message',
        showCloseButton: true,
        actions: const [MAction(label: 'OK', value: 'ok', isPrimary: true)],
      ).then((value) => result = value);
      await tester.pumpAndSettle();

      final closeIcon = find.byIcon(LucideIcons.x);
      expect(closeIcon, findsOneWidget);
      final closeRect = tester.getRect(closeIcon);
      final messageRect = tester.getRect(find.text('Titleless message'));
      expect(closeRect.bottom, lessThanOrEqualTo(messageRect.top));

      await tester.tap(closeIcon);
      await tester.pumpAndSettle();
      await future;
      expect(result, isNull);
    });

    testWidgets('showCloseButton defaults to false', (tester) async {
      await tester.pumpWidget(const MuiTestApp(home: Text('Anchor')));
      final anchor = tester.element(find.text('Anchor'));
      final shown = MAlert.show<void>(
        anchor,
        title: 'Default',
        actions: const [MAction(label: 'OK', isPrimary: true)],
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.x), findsNothing);
      Navigator.pop(anchor);
      await tester.pumpAndSettle();
      await shown;
    });

    testWidgets(
      'touch MAlert.prompt aligns MField edges and 12px corners with action buttons',
      (tester) async {
        await tester.pumpWidget(
          const MuiTestApp(
            density: MuiDensity.touch(),
            home: MScaffold(body: Text('Anchor')),
          ),
        );
        final anchor = tester.element(find.text('Anchor'));
        final future = MAlert.prompt(anchor, title: 'Rename', hintText: 'Name');
        await tester.pumpAndSettle();

        final fieldRect = tester.getRect(find.byType(MField));
        final cancelButton = find.byType(MActionButton<String>).first;
        final confirmButton = find.byType(MActionButton<String>).last;
        final cancelRect = tester.getRect(cancelButton);
        final confirmRect = tester.getRect(confirmButton);

        expect(fieldRect.left, closeTo(cancelRect.left, 0.01));
        expect(fieldRect.right, closeTo(confirmRect.right, 0.01));
        expect(
          tester.widget<MActionButton<String>>(cancelButton).borderRadius,
          BorderRadius.circular(12),
        );
        expect(
          tester.widget<MActionButton<String>>(confirmButton).borderRadius,
          BorderRadius.circular(12),
        );

        await tester.tap(cancelButton);
        await tester.pumpAndSettle();
        await future;
      },
    );

    testWidgets('pointer alert action bar aligns to visual end (left) in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: const MScaffold(body: Center(child: Text('Anchor'))),
        ),
      );
      final anchor = tester.element(find.text('Anchor'));
      final future = MAlert.show<void>(
        anchor,
        title: 'Confirm',
        actions: const [MAction(label: 'OK', isPrimary: true)],
      );
      await tester.pumpAndSettle();

      final surfaceRect = tester.getRect(
        find
            .ancestor(of: find.text('Confirm'), matching: find.byType(MSurface))
            .first,
      );
      final okRect = tester.getRect(find.byType(MActionButton<void>));
      expect(okRect.center.dx, lessThan(surfaceRect.center.dx));

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await future;
    });
  });
}
