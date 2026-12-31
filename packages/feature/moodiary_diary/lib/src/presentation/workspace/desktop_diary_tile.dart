part of 'desktop_diary_workspace.dart';

class DesktopNoSelectionView extends StatelessWidget {
  const DesktopNoSelectionView({
    super.key,
    required this.todayCount,
    required this.thisMonthCount,
    required this.streakDays,
    required this.onNewDiary,
    this.now,
  });

  final int todayCount;
  final int thisMonthCount;
  final int streakDays;
  final VoidCallback onNewDiary;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    final date = now ?? DateTime.now();
    final headline = todayCount == 0
        ? context.l10n.diary.noDiaryToday
        : context.l10n.diary.writtenTodayCount(count: todayCount);
    final statsParts = <String>[
      if (thisMonthCount > 0)
        context.l10n.diary.monthWrittenCount(count: thisMonthCount),
      if (streakDays > 0) context.l10n.diary.streakDaysCount(count: streakDays),
    ];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(48, 0, 48, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatDesktopMonthDayWeekday(context, date),
              textAlign: TextAlign.center,
              style: typography.bodySmall.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              headline,
              textAlign: TextAlign.center,
              style: typography.titleMedium.emphasized.text,
            ),
            if (statsParts.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                statsParts.join(' · '),
                textAlign: TextAlign.center,
                style: typography.bodyMedium.textMuted,
              ),
            ],
            const SizedBox(height: 20),
            _PrimaryNewDiaryButton(onPressed: onNewDiary),
          ],
        ),
      ),
    );
  }
}

class DesktopEmptyState extends StatelessWidget {
  const DesktopEmptyState({
    super.key,
    required this.onNewDiary,
    this.onSyncCloud,
    this.onLanReceive,
    this.onRestoreBackup,
    this.onImportMarkdown,
  });

  final VoidCallback onNewDiary;
  final VoidCallback? onSyncCloud;
  final VoidCallback? onLanReceive;
  final VoidCallback? onRestoreBackup;
  final VoidCallback? onImportMarkdown;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 24),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.bookOpen,
                      size: 32,
                      color: colors.textMuted,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.diary.welcomeTitle,
                      textAlign: TextAlign.center,
                      style: typography.titleLarge.emphasized.text,
                    ),
                    const SizedBox(height: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(
                        context.l10n.diary.welcomeSubtitle,
                        textAlign: TextAlign.center,
                        style: typography.bodyMedium.textMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _PrimaryNewDiaryButton(onPressed: onNewDiary, first: true),
                    const SizedBox(height: 32),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: MListGroup(
                        showLeadingIcons: true,
                        dividerIndent: MListTile.leadingTextInsetOf(context),
                        children: [
                          MListHeader(
                            title: context.l10n.diary.welcomeAlreadyHaveDiaries,
                            trailing:
                                onImportMarkdown != null &&
                                    MediaQuery.sizeOf(context).width >= 800
                                ? Text(
                                    context.l10n.export.dropHint,
                                    style: typography.bodySmall.textMuted,
                                  )
                                : null,
                            first: true,
                          ),
                          MListTile(
                            leading: const Icon(LucideIcons.cloud),
                            title: context.l10n.diary.welcomeSyncCloud,
                            subtitle:
                                context.l10n.diary.welcomeSyncCloudSubtitle,
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: onSyncCloud,
                          ),
                          MListTile(
                            leading: const Icon(LucideIcons.smartphone),
                            title: context.l10n.diary.welcomeLanReceive,
                            subtitle:
                                context.l10n.diary.welcomeLanReceiveSubtitle,
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: onLanReceive,
                          ),
                          MListTile(
                            leading: const Icon(LucideIcons.rotateCcw),
                            title: context.l10n.diary.welcomeRestoreBackup,
                            subtitle:
                                context.l10n.diary.welcomeRestoreBackupSubtitle,
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: onRestoreBackup,
                          ),
                          MListTile(
                            leading: const Icon(LucideIcons.download),
                            title: context.l10n.diary.welcomeImportMarkdown,
                            subtitle: context
                                .l10n
                                .diary
                                .welcomeImportMarkdownSubtitle,
                            trailing: const Icon(LucideIcons.chevronRight),
                            onTap: onImportMarkdown,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                spacing: 16,
                children: [
                  Expanded(
                    child: DataLocation(directory: AppFiles.dataDirectory),
                  ),
                  MButton(
                    variant: .plain,
                    size: .sm,
                    icon: const Icon(LucideIcons.lock, size: 14),
                    label: context.l10n.lock.setupAction,
                    onPressed: () =>
                        DesktopDiaryHostScope.of(context)
                            .settings(PrivacyRoute.path),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryNewDiaryButton extends StatelessWidget {
  const _PrimaryNewDiaryButton({required this.onPressed, this.first = false});
  final bool first;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final density = theme.density;
    final typography = theme.typography;
    final shortcut = MKeys.label(
      MKeys.primary(LogicalKeyboardKey.keyN, platform: theme.platform),
      platform: theme.platform,
    );

    return MInkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(density.controlMd),
      ),
      backgroundColor: colors.accent,
      hoverColor: colors.accentHover,
      pressedColor: colors.accentPressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: density.controlMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(
                LucideIcons.plus,
                size: density.icon,
                color: colors.onAccent,
              ),
              Text(
                first
                    ? context.l10n.diary.writeFirstDiary
                    : context.l10n.app.homePageAddDiaryButton,
                style: typography.labelLarge.onAccent,
              ),
              Text(
                shortcut,
                style: typography.bodyMedium.withColor(
                  colors.onAccent.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String diaryMetadataLine(BuildContext context, DiaryListRow row) {
  final rawWeather = row.weatherText?.trim();
  final weather = (rawWeather != null && rawWeather.isNotEmpty)
      ? rawWeather
      : (row.weatherIcon == null
            ? null
            : ManualWeather.fromCode(row.weatherIcon!)?.label(context));
  return [
    if (row.mood case final mood?) mood.label(context),
    if (weather != null && weather.isNotEmpty) weather,
    if (row.placeName case final place? when place.isNotEmpty) place,
    if (row.imageCount > 0)
      context.l10n.media.imageCount(count: row.imageCount),
    if (row.videoCount > 0)
      context.l10n.media.videoCount(count: row.videoCount),
    if (row.audioCount > 0)
      context.l10n.media.audioCount(count: row.audioCount),
    if (row.fileCount > 0) context.l10n.media.fileCount(count: row.fileCount),
  ].join(' · ');
}

class DesktopDiaryTile extends StatefulWidget {
  const DesktopDiaryTile({
    super.key,
    required this.row,
    required this.onTap,
    this.selected = false,
    this.multi = false,
    this.checked = false,
    this.entries = const [],
    this.cards = false,
    this.activeKey,
    this.date,
    this.lines = 1,
    this.query = '',
    this.spacing = 3,
    this.coverHeight,
    this.thumbnail,
    this.hoverAction,
    this.metadata,
  });
  final DiaryListRow row;
  final VoidCallback onTap;
  final bool selected, multi, checked, cards;
  final List<MMenuEntry<String>> entries;
  final Key? activeKey;
  final String? date, metadata;
  final int lines;
  final String query;
  final double spacing;
  final double? coverHeight, thumbnail;
  final Widget? hoverAction;
  @override
  State<DesktopDiaryTile> createState() => _DesktopDiaryTileState();
}

class _DesktopDiaryTileState extends State<DesktopDiaryTile> {
  bool targeted = false, hovered = false;
  @override
  Widget build(BuildContext context) {
    final row = widget.row,
        isSelected = widget.selected,
        checked = widget.checked,
        multi = widget.multi,
        open = widget.onTap,
        contextMenu = widget.entries;
    final l10n = context.l10n,
        theme = context.theme,
        colors = theme.colors,
        typography = theme.typography;
    final showMore = contextMenu.isNotEmpty && !multi && (targeted || hovered);
    final pending = row.id.isEmpty;
    final title = row.title.trim().split('\n').first;
    final meta = widget.metadata ?? diaryMetadataLine(context, row);
    final rowRadius = theme.containerBorderRadius(.group);

    Future<void> menu([Offset? position]) async {
      setState(() => targeted = true);
      try {
        if (position == null) {
          await MMenu.show(context, entries: contextMenu, alignEnd: true);
        } else {
          await MMenu.showAt(context, position, entries: contextMenu);
        }
      } finally {
        if (mounted) setState(() => targeted = false);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) {
          if (mounted && hovered) setState(() => hovered = false);
        },
        child: Semantics(
          button: true,
          selected: multi ? checked : isSelected,
          child: MInkWell(
            key: widget.activeKey ?? ValueKey(row.id),
            semanticButton: false,
            focusIndicator: .ring,
            borderRadius: rowRadius,
            backgroundColor: multi && widget.activeKey != null && !checked
                ? colors.fill
                : isSelected
                ? colors.selected
                : checked
                ? colors.fillHover
                : targeted
                ? colors.fill
                : widget.cards
                ? colors.fillSubtle
                : MColors.transparent,
            hoverColor: isSelected
                ? colors.selected
                : checked
                ? colors.fillHover
                : colors.fill,
            pressedColor: isSelected ? colors.selected : colors.fillHover,
            onTap: open,
            onSecondaryTapAt: pending || multi || contextMenu.isEmpty
                ? null
                : menu,
            onLongPressStart: pending || multi || contextMenu.isEmpty
                ? null
                : (d) => menu(d.globalPosition),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: widget.spacing,
                children: [
                  if (row.cover case final cover?
                      when widget.cards || widget.coverHeight != null)
                    SizedBox(
                      height: widget.coverHeight ?? 116,
                      child: DesktopDiaryCover(
                        cover,
                        radius: MuiRadius.inside(rowRadius, 9),
                      ),
                    ),
                  SizedBox(
                    height: 22,
                    child: Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: DiaryMatchText(
                            title.isEmpty ? l10n.common.untitled : title,
                            query: widget.query,
                            style: typography.bodyMedium.emphasized.text,
                          ),
                        ),
                        if (showMore && !pending) ...[
                          ?widget.hoverAction,
                          MIconButton(
                            diameter: 22,
                            tooltip: l10n.common.more,
                            icon: const Icon(LucideIcons.ellipsis, size: 14),
                            onPressed: menu,
                          ),
                        ] else
                          Text(
                            pending
                                ? l10n.insights.today
                                : widget.date ??
                                      formatDesktopRowDate(context, row.time),
                            style: typography.bodySmall.textMuted.tabular,
                          ),
                        if (multi && !pending) MSelectMark(selected: checked),
                      ],
                    ),
                  ),
                  if (row.excerpt.isNotEmpty ||
                      row.mood != null ||
                      meta.isNotEmpty ||
                      (widget.thumbnail != null && row.cover != null))
                    Row(
                      crossAxisAlignment: .start,
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: .stretch,
                            spacing: widget.spacing,
                            children: [
                              if (row.excerpt.isNotEmpty)
                                DiaryMatchText(
                                  row.excerpt,
                                  query: widget.query,
                                  maxLines: widget.lines,
                                  style: typography.bodySmall.textMuted,
                                ),
                              if (row.mood != null || meta.isNotEmpty)
                                Row(
                                  spacing: 6,
                                  children: [
                                    if (row.mood case final mood?)
                                      MoodGlyph(mood: mood, size: 14),
                                    if (meta.isNotEmpty)
                                      Expanded(
                                        child: DiaryMatchText(
                                          meta,
                                          query: widget.query,
                                          style: typography.bodySmall.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        if (row.cover case final cover?
                            when widget.thumbnail != null)
                          SizedBox.square(
                            dimension: widget.thumbnail,
                            child: DesktopDiaryCover(
                              cover,
                              radius: MuiRadius.inside(rowRadius, 8),
                              cacheWidth: 128,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DesktopDiaryCover extends StatelessWidget {
  const DesktopDiaryCover(
    this.cover, {
    super.key,
    required this.radius,
    this.cacheWidth = 560,
  });
  final DiaryVisualMedia cover;
  final BorderRadius radius;
  final int cacheWidth;
  @override
  Widget build(BuildContext context) => MClip(
    borderRadius: radius,
    child: Image.file(
      File(
        AppFiles.getRealPath(cover.isVideo ? 'thumbnail' : 'image', cover.name),
      ),
      cacheWidth: cacheWidth,
      fit: .cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}
