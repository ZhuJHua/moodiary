part of 'editor_widget.dart';

double _textWidth(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

Map<String, dynamic> _jsonMap(String? raw) {
  try {
    return raw == null ? {} : (jsonDecode(raw) as Map).cast<String, dynamic>();
  } catch (_) {
    return {};
  }
}

List<Map<String, dynamic>> _jsonList(Object? value) => value is List
    ? [
        for (final row in value)
          if (row is Map) row.cast<String, dynamic>(),
      ]
    : [];

/// A host action for opening details beside the compact diary date.
class EditorDetailsAction extends InheritedWidget {
  const EditorDetailsAction({
    super.key,
    required this.onPressed,
    required super.child,
  });
  final VoidCallback? onPressed;
  @override
  bool updateShouldNotify(EditorDetailsAction oldWidget) =>
      oldWidget.onPressed != onPressed;
}

class _DiaryHeader extends StatelessWidget {
  const _DiaryHeader({
    required this.host,
    this.font,
    required this.scale,
    this.metaReady = true,
    this.compact = false,
  });
  final MoodiaryEditorHost host;
  final String? font;
  final double scale;
  final bool metaReady;
  final bool compact;
  Future<void> _popover(
    BuildContext anchor,
    String kind, {
    int tagIndex = -1,
  }) async {
    final box = anchor.findRenderObject()! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final suspension = host._configuration.controller?.suspendInput();
    await host.holdSelection();
    await suspension?.ready;
    if (!anchor.mounted) return;
    if (kind == 'place') host._configuration.onLocateForPlaces?.call();
    final selected = await showGeneralDialog<VoidCallback>(
      context: anchor,
      barrierDismissible: true,
      barrierColor: MColors.transparent,
      barrierLabel: anchor.l10n.common.close,
      requestFocus: false,
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => CustomSingleChildLayout(
        delegate: _PopoverLayout(rect, MediaQuery.viewInsetsOf(context).bottom),
        child: ListenableBuilder(
          listenable: host,
          builder: (context, _) =>
              _MetaOptions(host: host, kind: kind, tagIndex: tagIndex),
        ),
      ),
    );
    selected?.call();
    await suspension?.resume();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: host._count,
    builder: (context, _, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final config = host._configuration,
        meta = host._meta,
        readOnly = host.readOnly,
        colors = context.theme.colors,
        l10n = context.l10n;
    final faint = Color.lerp(colors.background, colors.textMuted, .6)!,
        metaIcon = Color.lerp(colors.background, colors.textMuted, .7)!;
    final moods = _jsonList(meta['moods']),
        mood = moods.where((m) => m['value'] == meta['mood']).firstOrNull;
    final weather = meta['weather'] is Map
        ? (meta['weather'] as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    Widget button(
      String text,
      ValueChanged<BuildContext>? action, {
      double size = 13,
      bool emphasized = false,
      IconData? icon,
      Color? color,
      Color? iconColor,
      bool unset = false,
      String? semanticLabel,
    }) {
      final height = size * scale * (emphasized ? 1.4 : 1.43);
      final interactive = !readOnly && action != null;
      return Semantics(
        label: semanticLabel,
        button: interactive,
        child: Builder(
          builder: (anchor) {
            void trigger() => action!(anchor);
            Widget control = MInkWell(
              semanticButton: false,
              onTap: interactive ? trigger : null,
              borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: interactive ? 4 : 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 14 * scale,
                        color: iconColor ?? (unset ? colors.divider : metaIcon),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: SizedBox(
                        height: height,
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: _textStyle(
                            family: font,
                            size: size * scale,
                            height: emphasized ? 1.4 : 1.43,
                            weight: emphasized
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: color ?? (unset ? faint : colors.textMuted),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
            if (interactive) {
              control = MHitTarget(
                tapPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
                onTap: trigger,
                child: control,
              );
            }
            return control;
          },
        ),
      );
    }

    final facts = <Widget>[
      if (!readOnly || weather.isNotEmpty)
        button(
          weather['text'] as String? ?? l10n.editor.meta.weather,
          (anchor) => unawaited(_popover(anchor, 'weather')),
          icon:
              components.qweatherIcon(weather['icon'] as String?) ??
              LucideIcons.cloud,
          unset: weather.isEmpty,
        ),
      if (metaReady && (!readOnly || meta['position'] != null))
        button(
          meta['position'] as String? ?? l10n.editor.meta.place,
          (anchor) => unawaited(_popover(anchor, 'place')),
          icon: LucideIcons.mapPin,
          unset: meta['position'] == null,
        ),
      if (metaReady && (!readOnly || meta['category'] != null))
        button(
          meta['category'] as String? ?? l10n.editor.meta.category,
          (_) => config.onPickCategory?.call(),
          icon: LucideIcons.folder,
          unset: meta['category'] == null,
        ),
    ];
    final tags = (meta['tags'] as List? ?? const [])
        .whereType<String>()
        .toList();
    final dateText = meta['dateText'] as String? ?? '';
    final timeText = meta['subText'] as String? ?? '';
    if (compact) {
      if (meta.isEmpty || dateText.isEmpty) return const SizedBox.shrink();
      final details = context
          .dependOnInheritedWidgetOfExactType<EditorDetailsAction>()
          ?.onPressed;
      final summary = [
        mood?['label'],
        weather['text'],
        meta['position'],
        meta['category'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            button(
              dateText,
              config.onPickDate,
              size: 12,
              color: colors.textMuted,
            ),
            if (details != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: MInkWell(
                  onTap: details,
                  shape: const StadiumBorder(),
                  backgroundColor: colors.fill,
                  hoverColor: colors.fillHover,
                  pressedColor: colors.fillPressed,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: .min,
                      spacing: 4,
                      children: [
                        if (mood != null)
                          components.MoodGlyph(
                            mood: models.DiaryMood.values
                                .asNameMap()[meta['mood']],
                            size: 14,
                          ),
                        Flexible(
                          child: Text(
                            summary.isEmpty
                                ? context.l10n.common.details
                                : summary,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: context.theme.typography.bodySmall.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final countText =
        ' · ${context.l10n.diary.wordCount(count: host.characterCount ?? 0)}';
    Widget date() => button(
      dateText,
      config.onPickDate,
      size: 18,
      emphasized: true,
      color: colors.text,
    );
    double textWidth(String text, double size, FontWeight weight) => _textWidth(
      text,
      _textStyle(
        family: font,
        size: size * scale,
        weight: weight,
        color: colors.text,
      ),
    );

    // Holds the count's slot while it is computed off the first frame.
    final countWidth = readOnly
        ? textWidth(
            ' · ${context.l10n.diary.wordCount(count: host.characterCount ?? 99999)}',
            13,
            FontWeight.w400,
          )
        : 0.0;
    Widget time() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(timeText, config.onPickTime),
        if (readOnly)
          SizedBox(
            width: countWidth,
            child: host.characterCount == null
                ? null
                : Text(
                    countText,
                    style: _textStyle(
                      family: font,
                      size: 13 * scale,
                      weight: FontWeight.w400,
                      color: colors.textMuted,
                    ),
                  ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (meta.isNotEmpty) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (textWidth(dateText, 18, FontWeight.w600) +
                            8 +
                            textWidth(timeText, 13, FontWeight.w400) +
                            countWidth <=
                        constraints.maxWidth) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [date(), const SizedBox(width: 8), time()],
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [date(), time()],
                    );
                  },
                ),
              ),
              Builder(
                builder: (anchor) => MInkWell(
                  onTap: readOnly
                      ? null
                      : () => unawaited(_popover(anchor, 'mood')),
                  shape: const StadiumBorder(),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 28),
                    padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: mood == null
                          ? colors.fill
                          : _parseColor(
                              mood['color'] as String?,
                              colors.accent,
                            ).withValues(alpha: .18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: components.MoodGlyph(
                            mood: models.DiaryMood.values
                                .asNameMap()[meta['mood']],
                            size: 18 * scale,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          mood?['label'] as String? ??
                              l10n.editor.meta.moodUnset,
                          style: _textStyle(
                            family: font,
                            size: 13 * scale,
                            weight: FontWeight.w500,
                            color: mood == null
                                ? faint
                                : Color.lerp(
                                    colors.text,
                                    _parseColor(
                                      mood['color'] as String?,
                                      colors.accentText,
                                    ),
                                    .55,
                                  )!,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: 13 * 1.43 * scale),
                child: Wrap(spacing: 14, children: facts),
              ),
            ),
          if (tags.isNotEmpty || !readOnly)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Wrap(
                  spacing: 12,
                  children: [
                    for (final (index, tag) in tags.indexed)
                      button(
                        '#$tag',
                        (anchor) =>
                            unawaited(_popover(anchor, 'tag', tagIndex: index)),
                        color: faint,
                      ),
                    if (!readOnly)
                      button(
                        tags.isEmpty ? l10n.editor.meta.tag : '',
                        semanticLabel: tags.isEmpty
                            ? null
                            : l10n.editor.meta.addTag,
                        (_) => config.onAddTag?.call(),
                        icon: LucideIcons.hash,
                        color: faint,
                        iconColor: colors.divider,
                      ),
                  ],
                ),
              ),
            ),
          SizedBox(height: 20 * scale),
        ],
      ],
    );
  }
}

class _LinkedDiaries extends StatelessWidget {
  const _LinkedDiaries({required this.host});
  final MoodiaryEditorHost host;
  @override
  Widget build(BuildContext context) {
    final links = _jsonMap(host._configuration.linksJson),
        outgoing = _jsonList(links['outgoing']),
        incoming = _jsonList(links['incoming']);
    if (outgoing.isEmpty && incoming.isEmpty) return const SizedBox.shrink();
    final theme = context.theme;
    final colors = theme.colors;
    if (host._configuration.compactHeader) {
      final type = theme.typography;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MListDivider(indent: 0, endIndent: 0),
          const SizedBox(height: 12),
          Row(
            spacing: 8,
            children: [
              Text(
                context.l10n.diary.relatedDiaries,
                style: type.bodyMedium.emphasized.text,
              ),
              Text(
                '${outgoing.length + incoming.length}',
                style: type.bodySmall.textMuted.tabular,
              ),
              const Spacer(),
              MButton(
                size: .sm,
                variant: .link,
                label: context.l10n.diary.knowledgeGraph,
                onPressed: host._configuration.onOpenGraph,
              ),
            ],
          ),
          for (final (label, items, icon) in [
            (
              context.l10n.diary.graphOutgoing,
              outgoing,
              LucideIcons.arrowUpRight,
            ),
            (
              context.l10n.diary.graphIncoming,
              incoming,
              LucideIcons.cornerDownLeft,
            ),
          ])
            if (items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '$label · ${items.length}',
                  style: type.bodySmall.textMuted.tabular,
                ),
              ),
              for (final item in items)
                MInkWell(
                  borderRadius: theme.containerBorderRadius(.group),
                  onTap: () => host._configuration.onOpenDiaryLink?.call(
                    item['id'] as String,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 8,
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        Icon(icon, size: 14, color: colors.textMuted),
                        Expanded(
                          child: Text(
                            item['title'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.bodyMedium.text,
                          ),
                        ),
                        if (item['subtitle'] case final String date)
                          Text(date, style: type.bodySmall.textMuted.tabular),
                      ],
                    ),
                  ),
                ),
            ],
          const SizedBox(height: 24),
        ],
      );
    }
    final pad = theme.density.mode == .pointer ? 4.0 : 8.0;
    TextStyle text(
      double size, {
      bool dim = false,
      FontWeight weight = FontWeight.w400,
    }) => _textStyle(
      color: dim ? colors.textMuted : colors.text,
      size: size * host._configuration.fontScale,
      weight: weight,
    );
    return MSurface(
      margin: const EdgeInsets.only(top: 8, bottom: 24),
      padding: EdgeInsets.all(pad),
      child: Builder(
        builder: (context) {
          final outer =
              MuiRadius.of(context) ?? theme.containerBorderRadius(.group);
          final rowRadius = MuiRadius.inside(outer, pad);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 4, right: 4),
                child: Row(
                  children: [
                    Icon(LucideIcons.link, size: 16, color: colors.textMuted),
                    const SizedBox(width: 8),
                    Text(
                      links['title'] as String? ?? '',
                      style: text(14, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 8),
                    MTag(label: '${outgoing.length + incoming.length}'),
                    const Spacer(),
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: MIconButton(
                        tooltip: links['graphTip'] as String?,
                        onPressed: host._configuration.onOpenGraph,
                        icon: const Icon(LucideIcons.waypoints, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              for (final (label, items, icon) in [
                (links['outgoingLabel'], outgoing, LucideIcons.arrowUpRight),
                (links['incomingLabel'], incoming, LucideIcons.cornerDownLeft),
              ])
                if (items.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                    child: Text(
                      label as String? ?? '',
                      style: text(12, dim: true),
                    ),
                  ),
                  for (final item in items)
                    MInkWell(
                      borderRadius: rowRadius,
                      onTap: () => host._configuration.onOpenDiaryLink?.call(
                        item['id'] as String,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 8,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: colors.fill,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                icon,
                                size: 18,
                                color: colors.textMuted,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item['title'] as String? ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text(14, weight: FontWeight.w500),
                                  ),
                                  if (item['subtitle'] is String &&
                                      (item['subtitle'] as String).isNotEmpty)
                                    Text(
                                      item['subtitle'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text(12, dim: true),
                                    ),
                                ],
                              ),
                            ),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: colors.textMuted.withValues(alpha: .4),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
            ],
          );
        },
      ),
    );
  }
}
