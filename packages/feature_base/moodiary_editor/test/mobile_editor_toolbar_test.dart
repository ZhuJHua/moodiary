import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart'
    show RenderAnimatedOpacity, OpacityLayer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/src/editor/editor_widget.dart';
import 'package:moodiary_editor/src/ime/ime_height.dart';
import 'package:moodiary_editor/src/ime/ime_panel.dart';
import 'package:moodiary_editor/src/toolbar/context_items.dart';
import 'package:moodiary_editor/src/toolbar/editor_state.dart';
import 'package:moodiary_editor/src/toolbar/editor_toolbar_host.dart';
import 'package:moodiary_editor/src/toolbar/floating_bars.dart';
import 'package:moodiary_editor/src/toolbar/insert_item.dart';
import 'package:moodiary_editor/src/toolbar/mobile_editor_canvas.dart';
import 'package:moodiary_editor/src/toolbar/mobile_editor_toolbar.dart';
import 'package:moodiary_editor/src/toolbar/mobile_format_panel.dart';
import 'package:moodiary_editor/src/toolbar/mobile_insert_panel.dart';
import 'package:moodiary_editor/src/toolbar/mobile_record_panel.dart';
import 'package:moodiary_editor/src/toolbar/mobile_toolbar_button.dart';
import 'package:moodiary_editor/src/toolbar/toolbar_tools.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _FakeTarget implements ImeTarget {
  final focusedNotifier = ValueNotifier(false);
  final calls = <String>[];

  @override
  ValueListenable<bool> get focused => focusedNotifier;

  @override
  Future<bool> suppressKeyboard(bool suppressed) async {
    calls.add('suppress:$suppressed');
    return true;
  }

  @override
  Future<void> dismiss() async {
    calls.add('dismiss');
    focusedNotifier.value = false;
  }
}

void main() {
  group('mergeOrder', () {
    test('新默认项插到它默认位置前一个邻居之后', () {
      expect(mergeOrder(['a', 'b', 'c', 'd'], ['c', 'a', 'd']), [
        'c',
        'a',
        'b',
        'd',
      ]);
    });

    test('没有前邻居时插到最前', () {
      expect(mergeOrder(['a', 'b'], ['b']), ['a', 'b']);
    });

    test('用户移除过的默认项不再补回', () {
      expect(mergeOrder(['a', 'b', 'c'], ['c', 'a'], skip: {'b'}), ['c', 'a']);
    });
  });

  group('resolveToolbar', () {
    test('没有存过配置时用默认顺序', () {
      expect(resolveToolbar(null, {}), ToolbarTool.defaults);
      expect(resolveToolbar(const [], {}), ToolbarTool.defaults);
    });

    test('丢弃不认识的 id', () {
      final tools = resolveToolbar(
        ['bold', 'gone', 'image'],
        {'insert', 'format', 'task', 'link', 'diaryLink'},
      );
      expect(tools, [ToolbarTool.bold, ToolbarTool.image]);
    });

    test('全部移除后保持为空，不回落到默认', () {
      expect(
        resolveToolbar(const [], {
          for (final t in ToolbarTool.defaults) t.name,
        }),
        isEmpty,
      );
    });

    test('自选的非默认项保留，未移除的默认项按邻居补回', () {
      final tools = resolveToolbar(['insert', 'bold', 'format'], {'task'});
      expect(tools, [
        ToolbarTool.insert,
        ToolbarTool.bold,
        ToolbarTool.format,
        ToolbarTool.image,
        ToolbarTool.link,
        ToolbarTool.diaryLink,
      ]);
    });
  });

  testWidgets('selection tools scroll without displacing the keyboard toggle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            home: MScaffold(
              body: Align(
                alignment: .bottomCenter,
                child: MobileEditorToolbar(
                  contextKind: .text,
                  tools: ToolbarTool.selection,
                  toneOf: (_) => .plain,
                  enabledOf: (_) => true,
                  onTool: (_) {},
                  keyboardShown: true,
                  onKeyboardToggle: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Finder button(IconData icon) => find.ancestor(
      of: find.byIcon(icon),
      matching: find.byType(MobileToolIcon),
    );
    final toggle = tester.getTopLeft(button(LucideIcons.chevronDown)).dx;
    expect(find.byIcon(LucideIcons.plus), findsNothing);
    // The edge cuts a button in half, which shows that the row scrolls.
    final edge = tester.getRect(find.byType(SingleChildScrollView)).right;
    final cut = ToolbarTool.selection
        .map((tool) => tester.getRect(button(tool.icon)))
        .firstWhere((rect) => rect.right > edge);
    expect(cut.center.dx, closeTo(edge, 4));
    expect(cut.width, greaterThanOrEqualTo(36));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(button(LucideIcons.chevronDown)).dx, toggle);
    for (final tool in ToolbarTool.selection) {
      expect(
        tester.getTopRight(button(tool.icon)).dx,
        lessThanOrEqualTo(toggle),
      );
    }
  });

  testWidgets('媒体名称标签显示名称，没有名称时显示类型，点击触发重命名', (tester) async {
    var renames = 0;
    Future<void> mount(EditorNodeType type, String? name) => tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            home: MScaffold(
              body: Align(
                alignment: .bottomCenter,
                child: Builder(
                  builder: (context) {
                    final toolbar = buildToolbarContext(
                      context,
                      state: EditorState(
                        selection: .node,
                        node: EditorSelectedNode(
                          type: type,
                          attrs: {'src': 'audio-1.m4a', 'name': name},
                        ),
                      ),
                      exec: (_, [_]) {},
                      popover: null,
                      onTogglePopover: (_) {},
                      onRenameMedia: () => renames++,
                    );
                    return MobileEditorToolbar(
                      contextKind: toolbar.kind,
                      contextItems: toolbar.items,
                      tools: const [],
                      toneOf: (_) => .plain,
                      enabledOf: (_) => true,
                      onTool: (_) {},
                      keyboardShown: true,
                      onKeyboardToggle: () {},
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final chip = find.byType(ToolbarNameChip);
    Finder chipText(String text) =>
        find.descendant(of: chip, matching: find.text(text));

    await mount(.audio, '晨跑 录音');
    expect(chipText('晨跑 录音'), findsOneWidget);
    final name = find.semantics.byLabel('晨跑 录音');
    final semantics = name.evaluate().single;
    expect(semantics.tooltip, isEmpty);
    expect(semantics.hint, l10n.editor.toolbar.rename);
    tester.semantics.tap(name);
    expect(renames, 1);
    await tester.longPress(chip);
    await tester.pump();
    expect(find.text(l10n.editor.toolbar.rename), findsOneWidget);
    expect(renames, 1);

    await mount(.audio, null);
    expect(chipText(l10n.editor.toolbar.audio), findsOneWidget);

    await mount(.image, '  ');
    expect(chipText(l10n.editor.toolbar.image), findsOneWidget);

    await mount(.attachment, 'quarterly report final version (2).pdf' * 3);
    expect(tester.getSize(chip).width, lessThanOrEqualTo(160));
  });

  testWidgets('paper animation keeps the document mounted and skips desktop', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final controller = MoodiaryEditorController();
    var builds = 0;
    final document = Builder(
      builder: (context) {
        builds++;
        return const SizedBox.expand();
      },
    );
    Future<void> mount(bool editing, {bool desktop = false}) =>
        tester.pumpWidget(
          TranslationProvider(
            child: MuiTestApp(
              home: EditorToolbarHost(
                controller: controller,
                editable: editing,
                showBottomToolbar: !desktop,
                onInsertMedia: (_) async {},
                child: document,
              ),
            ),
          ),
        );
    await mount(false);
    expect(find.byType(MobileEditorToolbar), findsNothing);
    await mount(true);
    final element = tester.element(find.byWidget(document));
    await tester.pump(const Duration(milliseconds: 80));
    await mount(false);
    await tester.pump(const Duration(milliseconds: 40));
    await mount(true);
    await tester.pumpAndSettle();
    expect(tester.element(find.byWidget(document)), same(element));
    expect(builds, 1);
    await mount(false);
    await tester.pumpAndSettle();
    expect(find.byType(MobileEditorToolbar), findsNothing);
    expect(builds, 1);
    await mount(true, desktop: true);
    expect(find.byType(MobileEditorCanvas), findsNothing);
    expect(find.byType(MobileEditorToolbar), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  Future<ImePanelController<EditorPanel>> mountPanels(
    WidgetTester tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final controller = MoodiaryEditorController();
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          home: MScaffold(
            avoidKeyboard: false,
            body: EditorToolbarHost(
              controller: controller,
              editable: true,
              onInsertMedia: (_) async {},
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller.panel;
  }

  double paintedOpacity(WidgetTester tester, Type panel) {
    final fade = find.ancestor(
      of: find.byType(panel),
      matching: find.byType(FadeTransition),
    );
    if (fade.evaluate().isEmpty) return 0;
    final layer =
        tester.renderObject<RenderAnimatedOpacity>(fade.first).debugLayer
            as OpacityLayer?;
    return layer != null && layer.attached ? layer.alpha! / 255 : 0;
  }

  testWidgets('panel switches paint overlapping fades in both directions', (
    tester,
  ) async {
    final controller = await mountPanels(tester);
    controller.showPanel(.format);
    await tester.pumpAndSettle();

    var previous = MobileFormatPanel;
    for (final (panel, next) in [
      (EditorPanel.insert, MobileInsertPanel),
      (EditorPanel.record, MobileRecordPanel),
      (EditorPanel.insert, MobileInsertPanel),
      (EditorPanel.format, MobileFormatPanel),
    ]) {
      controller.showPanel(panel);
      await tester.pump();
      expect(paintedOpacity(tester, previous), 1);
      var overlap = false;
      for (var frame = 0; frame < 18; frame++) {
        final before = paintedOpacity(tester, previous);
        final after = paintedOpacity(tester, next);
        expect(
          before + after,
          greaterThan(.4),
          reason: '$previous to $next, frame $frame',
        );
        if (before > .1 && before < .95 && after > .1 && after < .95) {
          overlap = true;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(overlap, isTrue);
      expect(paintedOpacity(tester, previous), 0);
      expect(paintedOpacity(tester, next), 1);
      previous = next;
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'keyboard handoff freezes the painted recording panel until covered',
    (tester) async {
      final controller = await mountPanels(tester);
      addTearDown(tester.view.reset);
      controller.showPanel(.record);
      await tester.pumpAndSettle();
      final panel = find.byType(MobileRecordPanel);
      final original = tester.element(panel);
      final time = find.text('0:00');
      final label = find.semantics.byLabel(RegExp('0:00'));
      expect(time.hitTestable(), findsOneWidget);
      expect(label.evaluate(), hasLength(1));
      controller.showKeyboard();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(controller.panel, isNull);
      expect(tester.element(panel), same(original));
      expect(paintedOpacity(tester, MobileRecordPanel), 1);
      expect(TickerMode.valuesOf(original).enabled, isFalse);
      expect(time.hitTestable(), findsNothing);
      expect(label.evaluate(), isEmpty);
      tester.view.viewInsets = FakeViewPadding(
        bottom: 100 * tester.view.devicePixelRatio,
      );
      await tester.pump();
      expect(tester.element(panel), same(original));
      expect(paintedOpacity(tester, MobileRecordPanel), 1);
      tester.view.viewInsets = FakeViewPadding(
        bottom: 300 * tester.view.devicePixelRatio,
      );
      await tester.pump();
      expect(panel, findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'panels scroll at every size and keep the same space during a switch',
    (tester) async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      final controller = MoodiaryEditorController();
      final focus = controller.focusTarget as ValueNotifier<EditorFocusTarget>;
      final panel = find.byType(ImePanelContainer<EditorPanel>);
      final insertions = <InsertItem>[];
      ToolbarPrefs.save([.insert, .bold, .format]);
      for (final width in [320.0, 390.0, 820.0]) {
        tester.view.physicalSize = Size(width, width < 400 ? 640 : 1180);
        for (final scale in [1.0, 1.5, 2.0]) {
          await tester.pumpWidget(
            TranslationProvider(
              child: MuiTestApp(
                textScaler: TextScaler.linear(scale),
                brightness: scale == 1 ? .light : .dark,
                accent: scale == 2 ? .orange : .gray,
                disableAnimations: scale == 1.5,
                home: MScaffold(
                  avoidKeyboard: false,
                  body: EditorToolbarHost(
                    controller: controller,
                    editable: true,
                    onInsertMedia: (item) async => insertions.add(item),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          focus.value = .editor;
          await tester.pump();
          final plus = find.byIcon(LucideIcons.plus);
          expect(plus, findsOneWidget);
          final gap = tester.getCenter(plus) + const Offset(28, 0);
          await tester.tapAt(gap);
          await tester.pump();
          expect(focus.value, EditorFocusTarget.editor);
          expect(controller.panel.type, ImePanelType.keyboard);
          await tester.tap(plus);
          await tester.pumpAndSettle();
          final height = tester.getSize(panel).height;
          expect(controller.panel.panel, EditorPanel.insert);
          await tester.tap(find.byIcon(LucideIcons.images));
          expect(insertions.removeLast(), InsertItem.gallery);
          await tester.tap(find.byIcon(LucideIcons.type));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 65));
          expect(tester.getSize(panel).height, height);
          await tester.pumpAndSettle();
          expect(controller.panel.panel, EditorPanel.format);
          expect(tester.getSize(panel).height, height);
          await tester.drag(panel, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(
            find.byIcon(LucideIcons.removeFormatting).hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          controller.panel.hide();
          focus.value = .none;
          await tester.pumpAndSettle();
        }
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('large text keeps every block and context command reachable', (
    tester,
  ) async {
    final locale = LocaleSettings.currentLocale;
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
    addTearDown(() => LocaleSettings.setLocaleSync(locale));
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = MoodiaryEditorController();
    final state = controller.state as ValueNotifier<EditorState>;
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          textScaler: const TextScaler.linear(2),
          home: MScaffold(
            avoidKeyboard: false,
            body: EditorToolbarHost(
              controller: controller,
              editable: true,
              onInsertMedia: (_) async {},
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    for (final type in EditorNodeType.values) {
      state.value = EditorState(
        selection: .node,
        node: EditorSelectedNode(
          type: type,
          attrs: {'name': 'A long name ' * 8},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.plus), findsNothing);
      if (type == .horizontalRule || type == .image) {
        final button = find.byIcon(
          type == .image ? LucideIcons.moveHorizontal : LucideIcons.chevronDown,
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byType(FloatingCard), findsOneWidget);
      }
      await tester.drag(
        find.byType(MobileEditorToolbar),
        const Offset(-360, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.trash2).hitTestable(), findsOneWidget);
    }
    for (final (value, icon) in const [
      (EditorState(list: .bullet), LucideIcons.listIndentIncrease),
      (EditorState(block: .codeBlock), LucideIcons.arrowDownToLine),
      (EditorState(inTable: true), LucideIcons.tableProperties),
    ]) {
      state.value = value;
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.plus), findsOneWidget);
      expect(find.byIcon(icon), findsOneWidget);
    }
    await tester.ensureVisible(find.byIcon(LucideIcons.tableProperties));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(LucideIcons.tableProperties));
    await tester.pumpAndSettle();
    expect(find.byType(TableMenuBar), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'keyboard and panels share the safe area canvas in ${brightness.name}',
      (tester) async {
        KVStore.installForTesting(MemoryKVStorage());
        addTearDown(KVStore.resetForTesting);
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 3;
        tester.view.viewPadding = const FakeViewPadding(bottom: 60);
        addTearDown(tester.view.reset);
        final controller = MoodiaryEditorController();
        final focus =
            controller.focusTarget as ValueNotifier<EditorFocusTarget>;
        final theme = buildMuiTheme(
          brightness: brightness,
          accent: MuiAccent.grass,
        );
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            child: TranslationProvider(
              child: MuiTestApp(
                theme: theme,
                home: MScaffold(
                  avoidKeyboard: false,
                  body: EditorToolbarHost(
                    controller: controller,
                    editable: true,
                    onInsertMedia: (_) async {},
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );
        ImePanelContainer<EditorPanel> container() =>
            tester.widget(find.byType(ImePanelContainer<EditorPanel>));
        expect(container().backgroundColor, theme.colors.blocks.canvas);
        tester.view.viewInsets = const FakeViewPadding(bottom: 900);
        focus.value = .editor;
        await tester.pump();
        expect(controller.panel.type, ImePanelType.keyboard);
        expect(container().backgroundColor, theme.colors.blocks.canvas);

        tester.binding.handleAppLifecycleStateChanged(.paused);
        addTearDown(
          () => tester.binding.handleAppLifecycleStateChanged(.resumed),
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(controller.panel.type, ImePanelType.none);
        expect(focus.value, EditorFocusTarget.editor);
        expect(find.byType(MobileEditorToolbar), findsOneWidget);
        expect(container().backgroundColor, theme.colors.blocks.canvas);
        expect(
          tester.getSize(find.byType(ImePanelContainer<EditorPanel>)).height,
          20,
        );

        tester.binding.handleAppLifecycleStateChanged(.resumed);
        for (final panel in [EditorPanel.format, EditorPanel.insert]) {
          controller.panel.showPanel(panel);
          await tester.pumpAndSettle();
          expect(container().backgroundColor, theme.colors.blocks.canvas);
        }
        controller.panel.showPanel(.block);
        await tester.pumpAndSettle();
        expect(container().backgroundColor, theme.colors.blocks.canvas);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );
  }

  testWidgets('打字时选中块保留键盘，键盘收起后才换成块面板', (tester) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    addTearDown(tester.view.reset);
    final controller = MoodiaryEditorController();
    final focus = controller.focusTarget as ValueNotifier<EditorFocusTarget>;
    final state = controller.state as ValueNotifier<EditorState>;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            home: MScaffold(
              avoidKeyboard: false,
              body: EditorToolbarHost(
                controller: controller,
                editable: true,
                onInsertMedia: (_) async {},
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    focus.value = .editor;
    await tester.pump();
    expect(controller.panel.type, ImePanelType.keyboard);

    state.value = const EditorState(selection: .node);
    await tester.pump();
    expect(controller.panel.type, ImePanelType.keyboard);

    state.value = const EditorState();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    state.value = const EditorState(selection: .node);
    await tester.pumpAndSettle();
    expect(controller.panel.panel, EditorPanel.block);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('宽度弹层：吸附 ±3 并预览，按住拖动只在松手提交一次，点轨道和读屏步进立即提交', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previews = <int>[];
    final picks = <int?>[];
    Future<void> mount(int? current) => tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(
            home: MScaffold(
              body: Center(
                child: WidthPicker(
                  current: current,
                  onPreview: previews.add,
                  onPick: picks.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final slider = find.semantics.byPredicate(
      (node) => node.flagsCollection.isSlider,
    );
    String thumb() => slider.evaluate().single.value;
    Offset at(double percent) {
      final track = tester.getRect(find.byType(MSlider));
      return Offset(
        track.left + (percent - 25) / 75 * track.width,
        track.center.dy,
      );
    }

    void step({required bool up}) {
      if (up) {
        tester.semantics.increase(slider);
      } else {
        tester.semantics.decrease(slider);
      }
    }

    final t = l10n.editor.toolbar;

    await mount(null);
    expect(thumb(), '100%');
    expect(find.text(t.originalSize), findsOneWidget);
    await tester.tap(find.text(t.original));
    await tester.tap(find.text('50%'));
    expect(picks, [50]);

    final drag = await tester.startGesture(at(47.6));
    await tester.pump(const Duration(milliseconds: 200));
    await drag.moveTo(at(55));
    await tester.pump();
    await drag.moveTo(at(61.4));
    await tester.pump();
    expect(picks, [50]);
    await drag.up();
    await tester.pump();
    expect(previews.last, 61);
    expect(picks, [50, 61]);
    expect(thumb(), '61%');
    expect(find.text('61%'), findsOneWidget);

    await mount(61);
    await tester.tapAt(at(75.4));
    await tester.pump();
    expect(picks, [50, 61, 75]);

    final back = await tester.startGesture(at(75));
    await back.moveTo(at(63));
    await tester.pump();
    await back.moveTo(at(60.6));
    await tester.pump();
    await back.up();
    await tester.pump();
    expect(picks, [50, 61, 75]);
    expect(thumb(), '61%');

    step(up: true);
    await tester.pump();
    expect(picks, [50, 61, 75, 62]);

    await tester.tap(find.text(t.original));
    expect(picks, [50, 61, 75, 62, null]);

    await mount(100);
    step(up: false);
    await tester.pump();
    await mount(75);
    step(up: true);
    await tester.pump();
    expect(picks, [50, 61, 75, 62, null, 99, 76]);
    final cancelled = await tester.startGesture(at(75));
    await cancelled.moveTo(at(60));
    await cancelled.moveTo(at(53));
    await tester.pump();
    expect(thumb(), '50%');
    expect(picks.last, 76);
    final count = picks.length;
    await cancelled.cancel();
    await tester.pump();
    expect(picks.skip(count), [50]);
  });

  group('IME 高度', () {
    test('无效高度回落到默认值', () {
      expect(resolveImeHeight(null), defaultImeHeight);
      expect(resolveImeHeight(0), defaultImeHeight);
      expect(resolveImeHeight(280), 280);
    });

    test('面板高度不超过屏高一半减 48', () {
      expect(resolveImePanelHeight(400, 600), 252);
      expect(resolveImePanelHeight(240, 900), 240);
      expect(maxImePanelHeight(40), 0);
    });
  });

  group('ImePanelContainer', () {
    late _FakeTarget target;
    late ImePanelController<String> controller;
    late StreamController<double> heights;

    setUp(() {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      target = _FakeTarget();
      controller = ImePanelController<String>();
      heights = StreamController<double>.broadcast();
    });

    tearDown(() async {
      await heights.close();
    });

    Future<void> mount(WidgetTester tester, {double insets = 0}) =>
        tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 800),
              viewInsets: .only(bottom: insets),
              viewPadding: const .only(bottom: 20),
            ),
            child: Directionality(
              textDirection: .ltr,
              child: Align(
                alignment: .bottomCenter,
                child: ImePanelContainer<String>(
                  controller: controller,
                  target: target,
                  compact: (panel) => panel == 'block',
                  panelBuilder: (_, panel) => SizedBox(key: ValueKey(panel)),
                  keyboardHeights: heights.stream,
                ),
              ),
            ),
          ),
        );

    double height(WidgetTester tester) =>
        tester.getSize(find.byType(ImePanelContainer<String>)).height;

    Future<void> keyboardUp(WidgetTester tester) async {
      await mount(tester, insets: 300);
      target.focusedNotifier.value = true;
      await mount(tester, insets: 300);
      await tester.pumpAndSettle();
    }

    testWidgets('聚焦后键盘位跟随键盘高度', (tester) async {
      await keyboardUp(tester);
      expect(controller.type, ImePanelType.keyboard);
      expect(height(tester), 300);
    });

    testWidgets('键盘动画逐帧跟随，不叠加动画', (tester) async {
      await keyboardUp(tester);
      for (final insets in [220.0, 120.0, 40.0]) {
        await mount(tester, insets: insets);
        expect(height(tester), insets);
      }
      await mount(tester, insets: 150);
      expect(height(tester), 150);
    });

    testWidgets('从面板切回键盘时先保持面板高度，键盘盖住后跟随', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      await mount(tester);
      await tester.pumpAndSettle();
      controller.showKeyboard();
      await tester.pump();
      await mount(tester, insets: 100);
      await tester.pumpAndSettle();
      expect(height(tester), 300);
      await mount(tester, insets: 300);
      await mount(tester, insets: 260);
      expect(height(tester), 260);
    });

    testWidgets('原生高度一到就从面板切回键盘，占位直接取终态高度', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      await mount(tester);
      heights.add(0);
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.custom);

      heights.add(280);
      await tester.pump();
      expect(controller.type, ImePanelType.keyboard);
      await mount(tester, insets: 120);
      await tester.pumpAndSettle();
      expect(height(tester), 280);
      await mount(tester, insets: 280);
      await mount(tester, insets: 250);
      expect(height(tester), 250);
    });

    testWidgets('原生收起事件立即退回 none，收起途中的 insets 不会切回键盘', (tester) async {
      await keyboardUp(tester);
      heights.add(0);
      await tester.pump();
      expect(controller.type, ImePanelType.none);
      for (final insets in [200.0, 80.0]) {
        await mount(tester, insets: insets);
        expect(controller.type, ImePanelType.none);
        expect(height(tester), insets);
      }
    });

    testWidgets('回到前台时过时的收起事件不关键盘，键盘回来后收起才算用户操作', (tester) async {
      await keyboardUp(tester);
      tester.binding.handleAppLifecycleStateChanged(.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      await tester.pump();

      heights.add(0);
      await tester.pump();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, isNot(contains('dismiss')));
      expect(target.focused.value, isTrue);

      heights.add(300);
      await tester.pump();
      expect(controller.type, ImePanelType.keyboard);
      heights.add(0);
      await tester.pump();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, contains('dismiss'));
    });

    testWidgets('键盘已在回来时，旧收起动画结束的 insets 不算收起', (tester) async {
      await keyboardUp(tester);
      heights.add(300);
      await tester.pump();
      await mount(tester);
      await tester.pump();
      expect(controller.type, ImePanelType.keyboard);
      expect(target.calls, isNot(contains('dismiss')));
    });

    testWidgets('面板沿用量到的键盘高度并收起键盘', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.custom);
      expect(controller.panel, 'format');
      expect(target.calls, contains('suppress:true'));
      expect(height(tester), 300);
    });

    testWidgets('收起事件之前的可见事件是过时的，之后的才切回键盘', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      await mount(tester, insets: 300);
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.custom);

      await mount(tester);
      await mount(tester, insets: 300);
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.keyboard);
      expect(target.calls.last, 'suppress:false');
    });

    testWidgets(
      'closing slides the full panel out and releases it at the safe area',
      (tester) async {
        await mount(tester);
        controller.showPanel('format');
        await tester.pumpAndSettle();
        final panel = find.byKey(const ValueKey('format'));
        final rect = tester.getRect(panel);
        controller.hide();
        await tester.pump();
        expect(tester.getRect(panel), rect);
        await tester.pump(const Duration(milliseconds: 80));
        final moving = tester.getRect(panel);
        expect(moving.size, rect.size);
        expect(moving.top, greaterThan(rect.top));
        expect(moving.top, lessThan(rect.bottom));
        await tester.pumpAndSettle();
        expect(height(tester), 20);
        expect(panel, findsNothing);
      },
    );

    testWidgets('紧凑面板只留安全区高度', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('block');
      await tester.pumpAndSettle();
      expect(height(tester), 20);
    });

    testWidgets('容器卸载时面板状态复位并恢复键盘', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(controller.type, ImePanelType.none);
      expect(target.calls.last, 'suppress:false');
    });

    testWidgets('小窗下键盘不占 viewInsets，从面板切回后退回 none 且焦点保留', (tester) async {
      await keyboardUp(tester);
      controller.showPanel('format');
      await tester.pumpAndSettle();
      await mount(tester);
      controller.showKeyboard();
      await tester.pump();
      expect(height(tester), greaterThan(20));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, isNot(contains('dismiss')));
      expect(height(tester), 20);
    });

    testWidgets('悬浮键盘下面板照常可开', (tester) async {
      await mount(tester);
      target.focusedNotifier.value = true;
      await tester.pump();
      controller.showPanel('format');
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.custom);
    });

    testWidgets('hide 让输入目标失焦', (tester) async {
      await keyboardUp(tester);
      controller.hide();
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, contains('dismiss'));
    });

    testWidgets('安卓上用户收起键盘即失焦，iOS 保留焦点', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      await keyboardUp(tester);
      await mount(tester);
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, contains('dismiss'));

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      target.calls.clear();
      await mount(tester, insets: 300);
      await tester.pumpAndSettle();
      await mount(tester);
      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
      expect(controller.type, ImePanelType.none);
      expect(target.calls, isNot(contains('dismiss')));
    });

    testWidgets('安卓上代码语言菜单抑制键盘时收起不失焦', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      await keyboardUp(tester);
      target.calls.clear();

      controller.setKeyboardSuppressed(true);
      await mount(tester);
      await tester.pumpAndSettle();
      expect(controller.type, ImePanelType.keyboard);
      expect(target.calls, isNot(contains('dismiss')));

      controller.setKeyboardSuppressed(false);
    });

    testWidgets('release 失焦并等键盘真正退场', (tester) async {
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await keyboardUp(tester);
      var released = false;
      unawaited(controller.release().then((_) => released = true));
      await tester.pump();
      expect(controller.type, ImePanelType.none);
      expect(target.calls, contains('dismiss'));
      expect(released, isFalse);

      tester.view.resetViewInsets();
      await tester.pump();
      expect(released, isTrue);
    });
  });
  test('附件改名只改主文件名，扩展名跟实际文件走', () {
    expect(splitAttachmentName('旅行计划.pdf', 'file-1.pdf'), ('旅行计划', '.pdf'));
    expect(splitAttachmentName('合同.PDF', 'file-1.pdf'), ('合同', '.PDF'));
    expect(splitAttachmentName('笔记 v1.2', 'file-1.md'), ('笔记 v1.2', '.md'));
    expect(splitAttachmentName('奇怪.x-y', 'file-1.bin'), ('奇怪', '.x-y'));
    expect(splitAttachmentName('无扩展名', 'file-1.bin'), ('无扩展名', ''));
  });
}
