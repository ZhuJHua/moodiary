part of 'desktop_editor_pane.dart';

enum _AttachmentKind { image, video, audio, file }

typedef _AttachmentEntry = ({_AttachmentKind kind, String name});

class _DetailsPane extends ConsumerWidget {
  const _DetailsPane({
    required this.metadata,
    required this.qweatherReady,
    required this.diary,
    required this.editing,
    this.characterCount,
    this.incoming = 0,
    this.outgoing = 0,
    this.onAddTag,
  });
  final DiaryMetadataController metadata;
  final bool qweatherReady;
  final Diary? diary;
  final bool editing;
  final ValueListenable<int?>? characterCount;
  final int incoming, outgoing;
  final VoidCallback? onAddTag;

  Future<void> _pickWeather(
    BuildContext anchor,
    Diary d,
    DiaryMetadataPickers pick,
  ) async {
    final current = ManualWeather.fromCode(d.weather?.icon ?? '')?.code;
    final result = await MPopover.show<({String? code, bool auto})>(
      anchor,
      anchor: .widget(anchor),
      side: true,
      builder: (_) => _WeatherPickerPopover(
        current: current,
        canFetch: qweatherReady,
        canClear: d.weather != null,
      ),
    );

    if (result == null || !anchor.mounted) return;
    if (result.auto) {
      await pick.fetchWeather();
    } else if (result.code == null) {
      metadata.changeWeather(null);
    } else {
      pick.changeWeather(result.code!);
    }
  }

  Future<void> _pickPlace(
    BuildContext anchor,
    Diary d,
    List<Place> places,
    DiaryMetadataPickers pick,
  ) async {
    unawaited(metadata.locateForPlaces());
    const autoValue = '__auto__';
    const clearValue = '__clear__';
    const createValue = '__new__';
    final picked = await MMenu.show<String>(
      anchor,
      alignEnd: true,
      selected: d.placeId,
      entries: [
        if (qweatherReady) ...[
          MMenuEntry<String>(
            value: autoValue,
            label: anchor.l10n.diary.positionAuto,
          ),
          const MMenuDivider(),
        ],
        for (final place in places)
          MMenuEntry<String>(value: place.id, label: place.name),
        MMenuEntry(value: createValue, label: anchor.l10n.diary.addPlace),
        if (d.placeId != null) ...[
          const MMenuDivider(),
          MMenuEntry<String>(
            value: clearValue,
            label: anchor.l10n.diary.positionClear,
          ),
        ],
      ],
    );

    if (!anchor.mounted) return;
    if (picked == autoValue) {
      await pick.fetchPosition();
    } else if (picked == clearValue) {
      metadata.changePlace(null);
    } else if (picked == createValue) {
      await pick.newPlace();
    } else if (picked != null) {
      metadata.pickPlace(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = diary;
    if (d == null) return const SizedBox.shrink();
    final pick = DiaryMetadataPickers(context, ref, metadata);
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final references = ref.watch(
      diaryMetaReferencesProvider(categoryId: d.categoryId, placeId: d.placeId),
    );
    final tagsMap = ref.watch(tagsByIdProvider).value ?? const <String, Tag>{};
    final tags = resolveTagNames(d.tagIds, tagsMap);
    final attachments = <_AttachmentEntry>[
      for (final name in d.imageName) (kind: .image, name: name),
      for (final name in d.videoName) (kind: .video, name: name),
      for (final name in d.audioName) (kind: .audio, name: name),
      for (final name in d.fileName) (kind: .file, name: name),
    ];

    Widget row({
      required String label,
      required Widget value,
      void Function(BuildContext anchor)? onTap,
    }) {
      final interactive = editing && onTap != null;
      return Builder(
        builder: (anchor) => MInkWell(
          enabled: interactive,
          onTap: interactive ? () => onTap(anchor) : null,
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
          backgroundColor: MColors.transparent,
          hoverColor: colors.fill,
          pressedColor: colors.fillHover,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                spacing: 8,
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(label, style: typography.bodySmall.textMuted),
                  ),
                  Expanded(child: value),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget unset(String text) =>
        Text(text, style: typography.bodyMedium.textMuted);
    const line = Padding(
      padding: EdgeInsets.symmetric(vertical: 10),
      child: MListDivider(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopPaneHeader(title: context.l10n.common.details),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MoodRow(
                  mood: d.mood,
                  onChanged: editing ? metadata.changeMood : null,
                ),
                line,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    row(
                      label: context.l10n.editor.meta.weather,
                      onTap: (a) => unawaited(_pickWeather(a, d, pick)),
                      value: d.weather == null
                          ? unset(context.l10n.diary.pickWeather)
                          : Builder(
                              builder: (context) {
                                final w = d.weather!;
                                final label = w.text.trim().isNotEmpty
                                    ? w.text.trim()
                                    : ManualWeather.fromCode(w.icon)
                                              ?.label(context) ??
                                          '';
                                final temp = w.temp?.trim() ?? '';
                                final summary = temp.isNotEmpty
                                    ? (label.isEmpty
                                          ? '$temp°C'
                                          : '$label $temp°C')
                                    : label;
                                return Row(
                                  spacing: 6,
                                  children: [
                                    Icon(
                                      qweatherIcon(w.icon) ?? LucideIcons.cloud,
                                      size: 14,
                                      color: colors.textMuted,
                                    ),
                                    Flexible(
                                      child: Text(
                                        summary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            typography.bodyMedium.text.tabular,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                    row(
                      label: context.l10n.diary.mapPlaces,
                      onTap: (a) =>
                          unawaited(_pickPlace(a, d, references.places, pick)),
                      value: references.place == null
                          ? unset(context.l10n.diary.addPlace)
                          : Text(
                              references.place!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text,
                            ),
                    ),
                    row(
                      label: context.l10n.common.category,
                      onTap: (_) => unawaited(pick.pickCategory(d)),
                      value: references.category == null
                          ? unset(context.l10n.editor.noCategory)
                          : Row(
                              spacing: 6,
                              children: [
                                DesktopCategoryMark(references.category!),
                                Flexible(
                                  child: Text(
                                    references.category!.categoryName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: typography.bodyMedium.text,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    row(
                      label: context.l10n.diary.tags,
                      onTap: onAddTag == null ? null : (_) => onAddTag!(),
                      value: tags.isEmpty
                          ? unset(context.l10n.editor.meta.addTag)
                          : Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final tag in tags)
                                  MTag(label: '#${tag.name}'),
                              ],
                            ),
                    ),
                    row(
                      label: context.l10n.common.date,
                      onTap: (a) => unawaited(pick.pickDate(d, a)),
                      value: Text(
                        formatDesktopFullDateWeekday(context, d.time),
                        style: typography.bodyMedium.text.tabular,
                      ),
                    ),
                    row(
                      label: context.l10n.diary.time,
                      onTap: (a) => unawaited(pick.pickTime(d, a)),
                      value: Text(
                        formatDesktopClock(d.time),
                        style: typography.bodyMedium.text.tabular,
                      ),
                    ),
                  ],
                ),
                if (attachments.isNotEmpty) ...[
                  line,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.l10n.editor.toolbar.attachment,
                                style: typography.bodySmall.textMuted,
                              ),
                            ),
                            Text(
                              '${attachments.length}',
                              style: typography.bodySmall.textMuted.tabular,
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _AttachmentGrid(
                          controller: metadata.session.editor,
                          attachments: attachments,
                          allImages: d.imageName,
                        ),
                      ),
                    ],
                  ),
                ],
                if (incoming + outgoing > 0) ...[
                  line,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.l10n.diary.relatedDiaries,
                                style: typography.bodySmall.textMuted,
                              ),
                            ),
                            MButton(
                              size: .sm,
                              variant: .link,
                              label: context.l10n.diary.knowledgeGraph,
                              onPressed: () =>
                                  DesktopDiaryHostScope.of(context)
                                      .showGraph(d.id),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 16,
                          children: [
                            for (final (icon, text) in [
                              (
                                LucideIcons.arrowUpRight,
                                '$outgoing ${context.l10n.diary.graphOutgoing}',
                              ),
                              (
                                LucideIcons.cornerDownLeft,
                                '$incoming ${context.l10n.diary.graphIncoming}',
                              ),
                            ])
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 4,
                                children: [
                                  Icon(icon, size: 14, color: colors.textMuted),
                                  Text(
                                    text,
                                    style:
                                        typography.bodySmall.textMuted.tabular,
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const MListDivider(indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.all(16),
          child: _DetailsFooter(
            lastModified: d.lastModified,
            count: characterCount,
            fallback: _nonWhitespaceCount(d.contentText),
          ),
        ),
      ],
    );
  }
}

class _DetailsFooter extends ConsumerWidget {
  const _DetailsFooter({
    required this.lastModified,
    this.count,
    this.fallback = 0,
  });

  final DateTime lastModified;
  final ValueListenable<int?>? count;
  final int fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showWords = ref.watch(kvValueProvider(MoodiaryKVs.showWordCount));
    final style = context.theme.typography.bodySmall.textMuted.tabular;
    final local = lastModified.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final stamp = sameDay
        ? formatDesktopClock(local)
        : formatDesktopEntryTime(context, local);
    final updated = context.l10n.diary.updatedAt(time: stamp);
    if (!showWords) {
      return Text(updated, style: style);
    }
    Widget footerRow(int? live) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(
          context.l10n.diary.wordCount(count: live ?? fallback),
          style: style,
        ),
        Text(updated, style: style),
      ],
    );
    if (count case final listenable?) {
      return ValueListenableBuilder<int?>(
        valueListenable: listenable,
        builder: (_, live, _) => footerRow(live),
      );
    }
    return footerRow(null);
  }
}

class _WeatherPickerPopover extends StatelessWidget {
  const _WeatherPickerPopover({
    required this.current,
    required this.canFetch,
    required this.canClear,
  });

  final String? current;
  final bool canFetch;
  final bool canClear;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    return SizedBox(
      width: 280,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GridView.count(
              primary: false,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              mainAxisExtent: 58,
              children: [
                for (final weather in ManualWeather.values)
                  Semantics(
                    selected: current == weather.code,
                    button: true,
                    child: MInkWell(
                      semanticButton: false,
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(32),
                      ),
                      onTap: () => Navigator.pop(context, (
                        code: weather.code,
                        auto: false,
                      )),
                      backgroundColor: current == weather.code
                          ? colors.selected
                          : MColors.transparent,
                      hoverColor: colors.fillHover,
                      pressedColor: colors.fillPressed,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 4,
                        children: [
                          Icon(
                            qweatherIcon(weather.code) ?? LucideIcons.cloud,
                            size: 20,
                            color: current == weather.code
                                ? colors.text
                                : colors.textMuted,
                          ),
                          Text(
                            weather.label(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: current == weather.code
                                ? theme.typography.bodySmall.emphasized.text
                                : theme.typography.bodySmall.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (canFetch || canClear) ...[
              const MDivider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  if (canFetch)
                    MButton(
                      variant: .plain,
                      label: context.l10n.diary.weatherAuto,
                      onPressed: () =>
                          Navigator.pop(context, (code: null, auto: true)),
                    ),
                  if (canClear)
                    MButton(
                      variant: .plain,
                      label: context.l10n.diary.weatherClear,
                      onPressed: () =>
                          Navigator.pop(context, (code: null, auto: false)),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MoodRow extends StatefulWidget {
  const _MoodRow({required this.mood, required this.onChanged});
  final DiaryMood? mood;
  final ValueChanged<DiaryMood?>? onChanged;
  @override
  State<_MoodRow> createState() => _MoodRowState();
}

class _MoodRowState extends State<_MoodRow> {
  bool open = false;
  Future<void> _pick() async {
    setState(() => open = true);
    final result = await MPopover.show<({DiaryMood? mood})>(
      context,
      anchor: .widget(context),
      side: true,
      builder: (context) {
        final theme = context.theme;
        final colors = theme.colors;
        return SizedBox(
          width: 296,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  spacing: 2,
                  children: [
                    for (final mood in DiaryMood.values)
                      Expanded(
                        child: Semantics(
                          selected: widget.mood == mood,
                          child: MInkWell(
                            borderRadius: BorderRadius.circular(
                              MuiRadius.forHeight(32),
                            ),
                            onTap: () => Navigator.pop(context, (mood: mood)),
                            backgroundColor: mood == widget.mood
                                ? colors.selected
                                : MColors.transparent,
                            hoverColor: colors.fillHover,
                            pressedColor: colors.fillPressed,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                spacing: 5,
                                children: [
                                  MoodGlyph(mood: mood, size: 24),
                                  Text(
                                    mood.label(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typography.bodySmall.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (widget.mood != null) ...[
                  const MDivider(),
                  MButton(
                    variant: .plain,
                    label: context.l10n.diary.clearMood,
                    onPressed: () => Navigator.pop(context, (mood: null)),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => open = false);
    if (result != null) widget.onChanged?.call(result.mood);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    return MInkWell(
      onTap: widget.onChanged == null ? null : _pick,
      borderRadius: theme.containerBorderRadius(.group),
      backgroundColor: open ? colors.selected : MColors.transparent,
      hoverColor: colors.fill,
      pressedColor: colors.fillHover,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          spacing: 12,
          children: [
            MoodGlyph(mood: widget.mood, size: 28),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.editor.meta.mood,
                    style: theme.typography.bodySmall.textMuted,
                  ),
                  Text(
                    widget.mood?.label(context) ??
                        context.l10n.common.moodUnset,
                    style: theme.typography.bodyMedium.emphasized.text,
                  ),
                ],
              ),
            ),
            Icon(LucideIcons.chevronDown, size: 14, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _AttachmentGrid extends StatelessWidget {
  const _AttachmentGrid({
    required this.controller,
    required this.attachments,
    required this.allImages,
  });

  final MoodiaryEditorController controller;
  final List<_AttachmentEntry> attachments;
  final List<String> allImages;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final radius = context.theme.containerBorderRadius(.group);

    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: attachments.length,
      itemBuilder: (context, index) {
        final item = attachments[index];
        final (VoidCallback onTap, Widget content) = switch (item.kind) {
          .image => () {
            final path = AppFiles.getRealPath('image', item.name);
            return (
              () {
                final resolved = [
                  for (final name in allImages)
                    AppFiles.getRealPath('image', name),
                ];
                unawaited(controller.pauseMedia());
                unawaited(
                  MImageBrowser.show(
                    context,
                    images: resolved,
                    initialIndex: index,
                  ),
                );
              },
              Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 160,
                errorBuilder: (_, _, _) =>
                    Icon(LucideIcons.image, size: 16, color: colors.textMuted),
              ),
            );
          }(),
          .video => (
            () {
              unawaited(controller.pauseMedia());
              unawaited(MVideoPlayerPage.showByName(context, name: item.name));
            },
            Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(AppFiles.getRealPath('thumbnail', item.name)),
                  fit: BoxFit.cover,
                  cacheWidth: 160,
                  errorBuilder: (_, _, _) => Icon(
                    LucideIcons.video,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Icon(
                    LucideIcons.video,
                    size: 12,
                    color: colors.onMedia,
                  ),
                ),
              ],
            ),
          ),
          .audio => (
            () => controller.scrollToAudio(item.name),
            ValueListenableBuilder(
              valueListenable: controller.audioDurations,
              builder: (context, durations, _) {
                final duration = durations[item.name];
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    Icon(LucideIcons.mic, size: 16, color: colors.textMuted),
                    if (duration != null)
                      Text(
                        '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}',
                        style: context
                            .theme
                            .typography
                            .bodySmall
                            .textMuted
                            .tabular,
                      ),
                  ],
                );
              },
            ),
          ),
          .file => (
            () => unawaited(AttachmentLauncher.open(item.name)),
            Icon(LucideIcons.fileText, size: 16, color: colors.textMuted),
          ),
        };

        return MInkWell(
          onTap: onTap,
          borderRadius: radius,
          backgroundColor: colors.fillSubtle,
          hoverColor: colors.fill,
          pressedColor: colors.fillPressed,
          child: MClip(
            borderRadius: radius,
            child: SizedBox.expand(child: content),
          ),
        );
      },
    );
  }
}
