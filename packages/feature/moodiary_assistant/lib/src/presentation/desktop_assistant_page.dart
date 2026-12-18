part of 'assistant_page.dart';

class DesktopAssistantPage extends ConsumerStatefulWidget {
  const DesktopAssistantPage({
    super.key,
    required this.openSettings,
    required this.openDiary,
    this.citation,
    this.pasteImage,
    this.imageDropRegion,
    this.settingsRevision = 0,
    this.active = true,
  });

  final void Function(String path, {String? providerId}) openSettings;
  final ValueChanged<String> openDiary;
  final Future<bool> Function({
    required Future<bool> Function(List<String>) insertFiles,
    required Future<void> Function(Uint8List) insertPng,
  })?
  pasteImage;
  final Widget Function(Widget child, ValueChanged<List<String>>? onFiles)?
  imageDropRegion;
  final ({String id, int sequence})? citation;
  final int settingsRevision;
  final bool active;

  @override
  ConsumerState<DesktopAssistantPage> createState() =>
      _DesktopAssistantPageState();
}

class _DesktopAssistantPageState extends ConsumerState<DesktopAssistantPage> {
  List<ChatSession>? _sessions;
  late final StreamSubscription<void> _events;
  ChatSession? _initial;
  String? _citation;
  bool _collapsed = false;
  var _key = GlobalKey<_DesktopChatState>();

  @override
  void initState() {
    super.initState();
    _events = ref
        .read(chatRepositoryProvider)
        .sessionEvents
        .listen((_) => _load());
    _load();
  }

  Future<void> _load() async {
    final list = await ref.read(chatRepositoryProvider).getAllSessions();
    if (!mounted) return;
    setState(() {
      if (_sessions == null) {
        _citation = widget.citation?.id;
        if (_citation == null) _initial = list.firstOrNull;
      }
      _sessions = list;
    });
  }

  @override
  void didUpdateWidget(DesktopAssistantPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.citation != oldWidget.citation && widget.citation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _key.currentState?._switch(null, citation: widget.citation?.id);
        }
      });
    }
  }

  void _select(ChatSession? session, String? citation) {
    setState(() {
      _initial = session;
      _citation = citation;
      _key = GlobalKey<_DesktopChatState>();
    });
  }

  @override
  void dispose() {
    _events.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_sessions == null) return const Center(child: MSpinner());
    return _DesktopChat(
      key: _key,
      host: widget,
      sessions: _sessions!,
      initialSessionId: _initial?.id,
      initialTitle: _initial?.title,
      citedDiaryId: _citation,
      collapsed: _collapsed,
      toggle: () => setState(() => _collapsed = !_collapsed),
      select: _select,
    );
  }
}

// One chat state per selection keeps stream cancellation, permission scope,
// draft attachments and scroll position tied to the same conversation.
class _DesktopChat extends AssistantPage {
  const _DesktopChat({
    super.key,
    super.initialSessionId,
    super.initialTitle,
    super.citedDiaryId,
    required this.host,
    required this.sessions,
    required this.collapsed,
    required this.toggle,
    required this.select,
  });
  final DesktopAssistantPage host;
  final List<ChatSession> sessions;
  final bool collapsed;
  final VoidCallback toggle;
  final void Function(ChatSession?, String?) select;

  @override
  ConsumerState<_DesktopChat> createState() => _DesktopChatState();
}

class _DesktopChatState extends _AssistantPageState<_DesktopChat> {
  final _picker = OverlayPortalController();
  List<ProviderModels> _groups = const [];
  bool _fits = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _composerHeight = 0;
  }

  @override
  bool get _promptOnOpen => false;

  @override
  void didUpdateWidget(_DesktopChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.host;
    if (!widget.host.active && _picker.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.host.active && _picker.isShowing) {
          _picker.hide();
        }
      });
    }
    if (widget.host.settingsRevision != previous.settingsRevision) {
      _refreshReady();
    }
  }

  @override
  Future<void> _loadSessionById(String id) async {
    _loading = true;
    await _loadSession(widget.sessions.firstWhere((s) => s.id == id));
    if (mounted) setState(() => _loading = false);
  }

  @override
  Future<void> _openSettings() async =>
      widget.host.openSettings(AssistantSettingRoute.path);

  @override
  Future<void> _fillKey(String providerId) async => widget.host.openSettings(
    AssistantProviderEditRoute.path,
    providerId: providerId,
  );

  void _providersPage() =>
      widget.host.openSettings(AssistantProvidersRoute.path);

  @override
  Future<void> _pickModel() async {
    if (_sending) return;
    if (_picker.isShowing) {
      _picker.hide();
      return;
    }
    final groups = await _providerGroups();
    if (!mounted || _sending || !widget.host.active) return;
    if (groups.isEmpty) return _providersPage();
    setState(() => _groups = groups);
    _picker.show();
  }

  bool get _acceptImages =>
      mounted && widget.host.active && !_sending && _canSendImage;

  Future<bool> _attachFiles(List<String> paths) async {
    if (!_acceptImages) return false;
    final path = paths
        .where(
          (p) => NativeFilePicker.imageExtensions.contains(
            p.split('.').last.toLowerCase(),
          ),
        )
        .firstOrNull;
    if (path == null) return false;
    final generation = _generation;
    final name = await MediaManager.saveImage(
      XFile(path),
      decoder: ref.read(heifDecoderProvider),
    );
    if (mounted && _acceptImages && generation == _generation) {
      if (name == null) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
      } else {
        setState(() => _pendingImageName = name);
        _inputFocusNode.requestFocus();
      }
    }
    return true;
  }

  Future<void> _paste(PasteTextIntent intent) async {
    final focus = FocusManager.instance.primaryFocus;
    final pasted = await widget.host.pasteImage!(
      insertFiles: _attachFiles,
      insertPng: (bytes) async {
        if (!_acceptImages) return;
        final file = File(AppFiles.getCachePath('upload-${uuidV7()}.png'));
        try {
          await file.writeAsBytes(bytes);
          await _attachFiles([file.path]);
        } finally {
          if (await file.exists()) await file.delete();
        }
      },
    );
    if (!pasted &&
        mounted &&
        focus != null &&
        focus.hasPrimaryFocus &&
        focus.context != null) {
      await focus.context!
          .findAncestorStateOfType<EditableTextState>()
          ?.pasteText(intent.cause);
    }
  }

  Future<void> _switch(ChatSession? next, {String? citation}) async {
    if (!_fits && !widget.collapsed) widget.toggle();
    if (next != null && next.id == _session?.id) return;
    final a = context.l10n.assistant;
    if (_sending ||
        _inputController.text.isNotEmpty ||
        _pendingImageName != null ||
        _citedDiaryId != null) {
      final proceed = await MAlert.confirm(
        context,
        title: _sending ? a.stopAndSwitch : a.discardDraft,
        message: _sending ? a.partialReply : a.discardHint,
        confirmLabel: _sending ? a.stop : null,
        isDestructive: true,
      );
      if (!mounted || !proceed) return;
      _stop();
    }
    widget.select(next, citation);
  }

  Future<void> _rename(ChatSession session) async {
    final title = await MAlert.prompt(
      context,
      title: context.l10n.assistant.renameChat,
      initialValue: session.title,
    );
    if (!mounted || title == null || title.isEmpty) return;
    final repo = ref.read(chatRepositoryProvider);
    final latest = await repo.getSession(session.id);
    if (!mounted || latest == null) return;
    final updated = latest.copyWith(title: title);
    if (_session?.id == session.id) setState(() => _session = updated);
    await repo.upsertSession(updated);
  }

  Future<void> _delete(ChatSession session) async {
    final t = context.l10n;
    final confirmed = await MAlert.confirm(
      context,
      title: t.assistant.deleteChat,
      message: _sessionTitle(session, t),
      confirmLabel: t.common.delete,
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    final current = session.id == _session?.id;
    if (current) _stop();
    await ref.read(chatRepositoryProvider).deleteSession(session.id);
    if (mounted && current) {
      widget.select(
        widget.sessions.where((s) => s.id != session.id).firstOrNull,
        null,
      );
    }
  }

  List<MMenuEntry<String>> _actions(ChatSession session) => [
    MMenuEntry(
      value: 'rename',
      label: context.l10n.assistant.renameChat,
      icon: LucideIcons.pencil,
      onSelected: () => _rename(session),
    ),
    MMenuEntry(
      value: 'delete',
      label: context.l10n.assistant.deleteChat,
      icon: LucideIcons.trash2,
      isDestructive: true,
      onSelected: () => _delete(session),
    ),
  ];

  SingleActivator _shortcut(LogicalKeyboardKey key) =>
      MKeys.primary(key, shift: true, platform: context.theme.platform);

  Widget _newChat() => MIconButton(
    tooltip: context.l10n.assistant.newChat,
    shortcut: _shortcut(LogicalKeyboardKey.keyN),
    icon: const Icon(LucideIcons.squarePen, size: 16),
    tone: _session == null ? .tonal : .plain,
    onPressed: () => _switch(null),
  );

  Widget _settingsButton() => MIconButton(
    tooltip: context.l10n.assistant.menuSettings,
    icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
    onPressed: _openSettings,
  );

  Widget _rail() {
    final t = context.l10n;
    final selected = _session?.id;
    final groups = sessionHistoryGroups(widget.sessions, now: DateTime.now());
    return Column(
      children: [
        _ChatHeader(
          title: t.assistant.chats,
          small: true,
          actions: [_newChat(), _settingsButton()],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              for (final group in groups) ...[
                _HistoryGroupLabel(group.bucket),
                for (final session in group.sessions)
                  _SessionRow(
                    key: ValueKey(session.id),
                    title: _sessionTitle(session, t),
                    selected: session.id == selected,
                    streaming:
                        session.id == selected && _sending && _approval == null,
                    pending: session.id == selected && _approval != null,
                    time: switch (group.bucket) {
                      .today => TimeFormat.clock(session.updatedAt),
                      .last7 => TimeFormat.weekdayShort(session.updatedAt),
                      .earlier =>
                        '${session.updatedAt.toLocal().month}/${session.updatedAt.toLocal().day}',
                    },
                    entries: _actions(session),
                    onTap: () => _switch(session),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _unconfigured() {
    final a = context.l10n.assistant;
    return Column(
      children: [
        _ChatHeader(
          title: a.settingFunctionAIAssistant,
          actions: [_settingsButton()],
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: MEmptyState(
                  icon: LucideIcons.cloudOff,
                  title: a.noModelConnected,
                  description: a.connectHint,
                  action: Column(
                    mainAxisSize: .min,
                    spacing: 16,
                    children: [
                      MButton(label: a.connectModel, onPressed: _providersPage),
                      Text(
                        a.keyPrivacy,
                        textAlign: .center,
                        style: context.theme.typography.labelSmall.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    if (!_resolved || _loading) return const Center(child: MSpinner());
    if (_provider == null && widget.sessions.isEmpty && !_sending) {
      return _unconfigured();
    }
    return CallbackShortcuts(
      bindings: {
        _shortcut(LogicalKeyboardKey.keyN): () => _switch(null),
        _shortcut(LogicalKeyboardKey.backslash): widget.toggle,
        if (_sending)
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_inputController.value.composing.isCollapsed) _stop();
          },
      },
      child: MDockedPane(
        side: .start,
        defaultWidth: 256,
        maxWidth: 340,
        minContentWidth: 520,
        collapsed: widget.collapsed,
        onFitsChanged: (fits) {
          _fits = fits;
          if (!fits && !widget.collapsed) widget.toggle();
        },
        onOverlayDismiss: widget.toggle,
        pane: _rail(),
        child: Column(
          children: [
            _ChatHeader(
              title: _titleText(t),
              leading: [
                MIconButton(
                  icon: const Icon(LucideIcons.panelLeft, size: 16),
                  tone: widget.collapsed ? .plain : .tonal,
                  tooltip: t.assistant.toggleChats,
                  shortcut: _shortcut(LogicalKeyboardKey.backslash),
                  onPressed: widget.toggle,
                ),
                if (widget.collapsed) _newChat(),
              ],
              actions: [
                _MoreButton(
                  entries: [
                    MMenuEntry(
                      value: 'compact',
                      label: t.assistant.menuCompactNow,
                      icon: LucideIcons.foldVertical,
                      enabled: _session != null && !_sending,
                      onSelected: _compactNow,
                    ),
                    if (_session case final session?) ..._actions(session),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'settings',
                      label: t.assistant.menuSettings,
                      icon: LucideIcons.settings2,
                      onSelected: _openSettings,
                    ),
                  ],
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 772),
                  child: !_disclaimerAccepted
                      ? _DisclaimerGate(onReview: _showDisclaimer)
                      : DesktopDiaryScope(
                          open: widget.host.openDiary,
                          child: _canvas(),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.title,
    this.leading = const [],
    required this.actions,
    this.small = false,
  });
  final String title;
  final List<Widget> leading;
  final List<Widget> actions;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        spacing: 4,
        children: [
          ...leading,
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: .ellipsis,
              style:
                  (small ? type.bodyMedium : type.titleMedium).emphasized.text,
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.entries, this.size = 32});
  final List<MMenuEntry<String>> entries;
  final double size;

  @override
  Widget build(BuildContext context) => MMenuButton<String>(
    entries: entries,
    tooltip: context.l10n.common.more,
    onSelected: (_) {},
    child: SizedBox.square(
      dimension: size,
      child: Icon(
        LucideIcons.ellipsis,
        size: 16,
        color: context.theme.colors.textMuted,
      ),
    ),
  );
}

class _SessionRow extends StatefulWidget {
  const _SessionRow({
    super.key,
    required this.title,
    required this.selected,
    required this.pending,
    required this.streaming,
    required this.time,
    required this.entries,
    required this.onTap,
  });
  final String title;
  final bool selected;
  final bool pending;
  final bool streaming;
  final String time;
  final List<MMenuEntry<String>> entries;
  final VoidCallback onTap;

  @override
  State<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends State<_SessionRow> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final type = context.theme.typography;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Focus(
          canRequestFocus: false,
          onFocusChange: (value) => setState(() => _focus = value),
          child: Semantics(
            selected: widget.selected,
            child: MInkWell(
              onTap: widget.onTap,
              onSecondaryTapAt: (pos) =>
                  MMenu.showAt(context, pos, entries: widget.entries),
              borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
              backgroundColor: widget.selected
                  ? colors.selected
                  : MColors.transparent,
              hoverColor: widget.selected ? colors.fillHover : colors.fill,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  spacing: 6,
                  children: [
                    if (widget.pending)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: .circle,
                          color: colors.danger.solid,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: widget.selected
                            ? type.bodyMedium.emphasized.text
                            : type.bodyMedium.text,
                      ),
                    ),
                    if (_hover || _focus)
                      _MoreButton(entries: widget.entries, size: 24)
                    else if (widget.streaming)
                      const MSpinner(size: MSpinner.xs)
                    else
                      Text(
                        widget.pending
                            ? context.l10n.assistant.pendingApproval
                            : widget.time,
                        style: type.labelSmall.textMuted.tabular,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
