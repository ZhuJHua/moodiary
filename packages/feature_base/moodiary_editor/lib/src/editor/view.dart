part of 'editor_widget.dart';

class _MoodiaryEditorState extends ConsumerState<MoodiaryEditor>
    with WidgetsBindingObserver, RouteAware {
  late final MoodiaryEditorHost host;
  // The caret has to clear the 44 px link bar floating 8 px above the bottom.
  bool _linkBar = false;

  void _stateChanged() {
    final state = host.state.value,
        linkBar = state.link != null && state.selection == .caret;
    if (linkBar != _linkBar && mounted) setState(() => _linkBar = linkBar);
  }

  bool _escape() {
    final controller = widget.controller;
    if (controller?.dismissTransient?.call() == true) return true;
    if (controller?.searchOpen.value == true) {
      unawaited(controller!.closeSearch());
      return true;
    }
    if (controller?.panel.type == .custom) {
      controller!.panel.showKeyboard();
      return true;
    }
    return false;
  }

  ft.TiptapEditorStyle? _style;
  MuiColors? _colors;
  (Brightness, String?, double, bool, bool)? _styleKey;
  late final ft.TiptapCodeHighlighter _codeHighlight = _highlight;
  (String, String?)? _fontKey;
  (String?, double, String?, bool, bool, bool)? _headerKey;
  Widget? _header;
  late final ft.TiptapNodeViewBuilder _codeBlockHeader = _buildCodeHeader;
  MMenuPanelController? _languageMenu;
  void _setLanguageMenu(MMenuPanelController? menu, {bool defer = false}) {
    if (identical(_languageMenu, menu)) return;
    _languageMenu = menu;
    widget.controller?.panel.setKeyboardSuppressed(menu != null);
    if (!mounted) return;
    if (defer ||
        WidgetsBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  Widget _buildCodeHeader(BuildContext context, ft.TiptapNodeView node) =>
      _CodeHeader(
        node: node,
        editor: host.editor,
        readOnly: host.readOnly,
        onMenuOpened: _setLanguageMenu,
        onMenuClosed: (menu, {bool disposing = false}) {
          if (identical(_languageMenu, menu)) {
            _setLanguageMenu(null, defer: disposing);
          }
        },
      );
  @override
  void initState() {
    super.initState();
    host = MoodiaryEditorHost(
      widget,
      videoPortFactory: (source) =>
          ref.read(components.videoPlayerPortFactoryProvider)(source),
    );
    widget.controller?._bind(host);
    host._viewChanges.addListener(_changed);
    host.state.addListener(_stateChanged);
    host.editor.onPasteConverted = _offerRestore;
    WidgetsBinding.instance.addObserver(this);
  }

  VoidCallback? _dismissRestore;
  Object? _restoreState;

  void _offerRestore(ft.TiptapPasteConversion conversion) {
    _closeRestore();
    if (!mounted) return;
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox;
    final bottom = box.localToGlobal(box.size.bottomLeft(Offset.zero)).dy;
    _restoreState = host.editor.state;
    _dismissRestore = MSnackbar.show(
      context,
      message: switch (conversion) {
        .markdown => l10n.editor.toolbar.pasteFormatted,
        .richText => l10n.editor.toolbar.pasteKeptFormat,
      },
      action: MSnackbarAction(
        label: switch (conversion) {
          .markdown => l10n.editor.toolbar.restoreOriginal,
          .richText => l10n.editor.toolbar.pasteUsePlain,
        },
        onPressed: host.editor.restorePastedText,
      ),
      bottom: MediaQuery.sizeOf(context).height - bottom + 8,
    );
    host.editor.addListener(_watchRestore);
  }

  // Any later edit or caret move ends the offer.
  void _watchRestore() {
    if (!identical(host.editor.state, _restoreState)) _closeRestore();
  }

  void _closeRestore() {
    host.editor.removeListener(_watchRestore);
    _dismissRestore?.call();
    _dismissRestore = null;
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) moodiaryRouteObserver.subscribe(this, route);
    // The desktop shell keeps a hidden section mounted with its tickers off.
    if (!TickerMode.valuesOf(context).enabled) unawaited(host.pauseMedia());
  }

  @override
  void didPushNext() => unawaited(host.pauseMedia());

  @override
  void didUpdateWidget(MoodiaryEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._unbind(host);
      widget.controller?._bind(host);
    }
    host.update(widget, notifyView: false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(host.pauseMedia());
    }
    if (state != AppLifecycleState.resumed) unawaited(host.flush());
  }

  @override
  void dispose() {
    if (_languageMenu != null) {
      _languageMenu = null;
      widget.controller?.panel.setKeyboardSuppressed(false);
    }
    _closeRestore();
    WidgetsBinding.instance.removeObserver(this);
    moodiaryRouteObserver.unsubscribe(this);
    host._viewChanges.removeListener(_changed);
    host.state.removeListener(_stateChanged);
    unawaited(host.flush());
    widget.controller?._unbind(host);
    host.dispose();
    super.dispose();
  }

  Widget _contextMenu(
    BuildContext context,
    ft.TiptapContextMenuDetails details,
  ) {
    final labels = WidgetsLocalizations.of(context);
    final pos = host.editor.state.doc.resolve(host.editor.state.selection.from);
    final chip = pos.nodeAfter?.type == ft.referenceNodeType
        ? pos.nodeAfter
        : pos.nodeBefore?.type == ft.referenceNodeType
        ? pos.nodeBefore
        : null;
    return MTextSelectionMenu(
      anchorAbove: details.anchorAbove,
      anchorBelow: details.anchorBelow,
      onDismiss: details.hide,
      items: [
        if (chip != null)
          (
            LucideIcons.bookOpen,
            context.l10n.editor.toolbar.openLink,
            () {
              details.hide();
              widget.onOpenDiaryLink?.call(chip.attrs['id'] as String);
            },
          ),
        if (details.cut case final cut?)
          (LucideIcons.scissors, labels.cutButtonLabel, cut),
        if (details.copy case final copy?)
          (LucideIcons.copy, labels.copyButtonLabel, copy),
        if (details.paste case final paste?)
          (LucideIcons.clipboardPaste, labels.pasteButtonLabel, paste),
        if (details.selectAll case final selectAll?)
          (LucideIcons.textSelect, labels.selectAllButtonLabel, selectAll),
      ],
    );
  }

  TextSpan _highlight(String? language, String text) {
    return buildCodeHighlight(language, text, context.theme.brightness);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors, font = widget.fontResolver?.call();
    final styleKey = (
      context.theme.brightness,
      font?.family,
      widget.fontScale,
      widget.firstLineIndent,
      widget.compactHeader,
    );
    if (_styleKey != styleKey || _colors != colors) {
      _styleKey = styleKey;
      _colors = colors;
      _style = buildEditorStyle(
        colors: colors,
        brightness: context.theme.brightness,
        fontFamily: font?.family,
        fontScale: widget.fontScale,
        firstLineIndent: widget.firstLineIndent,
        desktop: widget.compactHeader,
      );
    }
    final fontKey = font == null ? null : (font.family, font.path);
    if (font != null && _fontKey != fontKey) {
      unawaited(
        FontManager.loadFont(fontName: font.family, fontPath: font.path),
      );
    }
    _fontKey = fontKey;
    widget.controller?._applyPendingFocus();
    final headerKey = (
      font?.family,
      widget.fontScale,
      widget.metaJson,
      host.readOnly,
      widget.metaReady,
      widget.compactHeader,
    );
    if (_header == null || _headerKey != headerKey) {
      _headerKey = headerKey;
      _header = _DiaryHeader(
        host: host,
        font: font?.family,
        scale: widget.fontScale,
        metaReady: widget.metaReady,
        compact: widget.compactHeader,
      );
    }
    return MSurface(
      color: context.theme.colors.background,
      radius: 0,
      child: MediaQuery.withNoTextScaling(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: MComposingScope(
                isComposing: () {
                  final range = host.editor.composing;
                  return range.isValid && !range.isCollapsed;
                },
                child: ft.TiptapEditor(
                  key: host.editorKey,
                  controller: host.editor,
                  focusNode: host.bodyFocus,
                  scrollController: host.scroll,
                  readOnly: host.readOnly,
                  keyboardEnabled: !host.panelMode && _languageMenu == null,
                  style: _style!,
                  codeHighlighter: _codeHighlight,
                  placeholder: host._loading
                      ? ''
                      : widget.compactHeader
                      ? context.l10n.editor.draftHint
                      : context.l10n.editor.content.bodyPlaceholder,
                  // Only for the caret ring: a document that fits must not
                  // scroll.
                  caretBottomMargin: _linkBar && !host.readOnly ? 12 + 52 : 12,
                  onEditingTap: () => widget.controller?.panel.showKeyboard(),
                  onFind: widget.controller?.openSearch,
                  onEditLink: () =>
                      unawaited(widget.controller?.editLink(context)),
                  onEscape: _escape,
                  onOverlayKey: (event) =>
                      _languageMenu?.handleKey(event) ?? KeyEventResult.ignored,
                  header: _header,
                  footer: host.readOnly || widget.compactHeader
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 24),
                            _LinkedDiaries(host: host),
                            // Read mode runs under the gesture bar, like iOS.
                            SizedBox(
                              height: MediaQuery.viewPaddingOf(context).bottom,
                            ),
                          ],
                        )
                      : null,
                  nodeViews: host.nodeViews,
                  nodeHeightEstimator: host.estimateNodeHeight,
                  codeBlockHeader: _codeBlockHeader,
                  contextMenuBuilder: _contextMenu,
                  onLinkTap: widget.onUrlTap,
                  onReferenceTap: widget.onOpenDiaryLink,
                  onPasteText: parsePastedMarkdown,
                  onPasteImage: host.pasteImage,
                  onPasteClipboard: host.pasteClipboard,
                  onCopyClipboard: host.copyClipboard,
                ),
              ),
            ),
            ValueListenableBuilder<ft.TiptapReferenceSuggestion?>(
              valueListenable: host.editor.suggestion,
              builder: (context, suggestion, _) {
                if (suggestion == null || host.readOnly) {
                  return const SizedBox.shrink();
                }
                return Positioned(
                  left: 16,
                  right: 16,
                  bottom: 8,
                  child: MSurface(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          if (suggestion.loading)
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: Center(child: MSpinner(size: MSpinner.lg)),
                            ),
                          for (final item in suggestion.items)
                            MListTile(
                              title: item.label,
                              onTap: () => host.editor.insertReference(item),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
