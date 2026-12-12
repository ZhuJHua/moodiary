import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/action_bar.dart' show MActionBar;
import 'package:mui/src/components/primitives/icon_disc.dart';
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

      expect(
        find.ancestor(
          of: find.byType(MActionBar<void>),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).border != null,
          ),
        ),
        findsNothing,
      );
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

    testWidgets('pointer sheet respects custom width and clamps cleanly', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            width: 400,
            builder: (_) =>
                const MSheetScaffold<void>(title: 'Choose', child: Text('One')),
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
    });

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
      MSheet.show<void>(
        context,
        builder: (_) => const MSheetScaffold<void>(
          title: 'Mode',
          actions: [MAction(label: 'Cancel', role: .cancel)],
          child: Text('One'),
        ),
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
                onPressed: () => MSheet.show<void>(
                  context,
                  builder: (_) => const MSheetScaffold<void>(
                    title: 'Share as',
                    icon: LucideIcons.share2,
                    child: Text('PDF'),
                  ),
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

  testWidgets(
    'folding and unfolding MSheetScaffold header preserves child form state and focus',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(600, 600);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        host(
          (context) => MSheet.show<void>(
            context,
            builder: (_) => const MSheetScaffold<void>(
              title: 'Edit title',
              actions: [MAction(label: 'Done', isPrimary: true)],
              child: MField(hintText: 'Note'),
            ),
          ),
        ),
      );
      await open(tester);

      final field = find.byType(EditableText);
      await tester.tap(field);
      await tester.pump();
      await tester.enterText(field, 'draft note');
      await tester.pump();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

      // Shrink height below 240px to fold the header into the scroll view.
      tester.view.physicalSize = const Size(600, 220);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(field).controller.text, 'draft note');
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

      // Restore tall height to unfold the header back out of the scroll view.
      tester.view.physicalSize = const Size(600, 600);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(field).controller.text, 'draft note');
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    },
  );
}
