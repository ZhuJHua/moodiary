part of 'desktop_media_page.dart';

String _sourceTitle(BuildContext context, DiarySummary? source) {
  if (source == null) return context.l10n.common.untitled;
  if (source.heading.isNotEmpty) return source.heading;
  final first = source.contentPreview.trim().split('\n').first;
  return first.isEmpty ? context.l10n.common.untitled : first;
}

class _Inspector extends ConsumerWidget {
  const _Inspector({
    super.key,
    required this.host,
    required this.type,
    required this.item,
    this.viewer = false,
  });
  final _MediaState host;
  final MediaType type;
  final MediaItem item;
  final bool viewer;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final typo = theme.typography;
    final local = ref.watch(localMediaProvider(type, item.fileName));
    final file = local.value;
    final visual = type.visual && file != null
        ? ref.watch(visualInfoProvider(type, item.fileName)).value
        : null;
    final duration = type == .audio && file != null
        ? ref.watch(audioDurationProvider(item.fileName)).value
        : visual?.duration;
    final source = ref.watch(mediaSourceProvider(item.diaryId)).value;
    final weather = source?.weatherIcon;
    final place = source?.placeId;
    final photoCount = source?.imageCount ?? 0;
    final caption = [
      if (source?.mood case final mood?) mood.label(context),
      if (weather != null) ?ManualWeather.fromCode(weather)?.label(context),
      if (place != null) ?ref.watch(placeByIdProvider(place))?.name,
      if (type == .image && photoCount > 0)
        context.l10n.media.imageCount(count: photoCount),
    ].join(' · ');
    final title = _sourceTitle(context, source);
    final text = source?.contentPreview.trim() ?? '';
    final excerpt = text.startsWith(title)
        ? text.substring(title.length).trim()
        : text;
    final radius = theme.containerRadius(.group);
    final open = MButton(
      variant: .neutral,
      size: viewer ? .md : .sm,
      label: context.l10n.media.openWith,
      icon: const Icon(LucideIcons.externalLink, size: 15),
      onPressed: () => host.openWith(item),
    );
    final info = <String, String>{
      context.l10n.common.date: formatEditorDateTime(context, item.time),
      if (duration != null && duration > Duration.zero)
        context.l10n.media.duration: TimeFormat.mediaDuration(duration),
      if (visual != null && visual.width > 0 && visual.height > 0)
        context.l10n.ui.imageBrowserInfoResolution:
            '${visual.width} × ${visual.height}',
      if (file != null) context.l10n.ui.imageBrowserInfoSize: _size(file.bytes),
      if (item.extension.isNotEmpty)
        context.l10n.ui.imageBrowserInfoFormat: item.extension,
      if (file == null && !local.isLoading)
        context.l10n.media.status: context.l10n.media.waitingSync,
      (type.visual
              ? context.l10n.common.fileName
              : context.l10n.media.storedName):
          item.fileName,
      if (viewer && file != null)
        context.l10n.ui.imageBrowserInfoModified: formatEditorDateTime(
          context,
          file.modified,
        ),
    };
    Widget section(String label) => Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 10),
      child: Text(label, style: typo.bodySmall.emphasized.textMuted),
    );
    final body = SliverList.list(
      children: [
        if (!viewer) ...[
          if (type.visual && file != null)
            AspectRatio(
              aspectRatio: type == .video ? 16 / 9 : 3 / 2,
              child: MInkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: () => host.openItem(item),
                child: _Thumbnail(item: item, type: type),
              ),
            ),
          if (!type.visual)
            MInkWell(
              onTap: () => host.rename(item),
              borderRadius: BorderRadius.circular(radius),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  spacing: 8,
                  children: [
                    if (type == .file)
                      FileTypeIcon(
                        item.extension,
                        size: 44,
                        color: theme.colors.textMuted,
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: .start,
                        children: [
                          Text(
                            item.label,
                            style: typo.bodyMedium.emphasized.text,
                            maxLines: 2,
                            overflow: .ellipsis,
                          ),
                          if (file != null)
                            Text(
                              [
                                if (type == .audio && duration != null)
                                  TimeFormat.mediaDuration(duration)
                                else if (item.extension.isNotEmpty)
                                  item.extension,
                                _size(file.bytes),
                              ].join(' · '),
                              style: typo.bodySmall.textMuted,
                            ),
                        ],
                      ),
                    ),
                    MIconButton(
                      icon: const Icon(LucideIcons.pencil),
                      tooltip: context.l10n.media.rename,
                      onPressed: () => host.rename(item),
                    ),
                  ],
                ),
              ),
            ),
          if (file != null) ...[
            if (type == .audio)
              _AudioPanel(
                host: host,
                item: item,
                path: file.file.path,
                duration: duration,
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: .center,
              children: [
                if (type.visual)
                  MButton(
                    size: .sm,
                    label: type == .image
                        ? context.l10n.media.view
                        : context.l10n.media.playVideo,
                    icon: Icon(
                      type == .image ? LucideIcons.expand : LucideIcons.play,
                      size: 14,
                    ),
                    onPressed: () => host.openItem(item),
                  )
                else
                  open,
                MButton(
                  size: .sm,
                  variant: .neutral,
                  label: context.l10n.media.download,
                  icon: const Icon(LucideIcons.download, size: 14),
                  onPressed: () => host.exportOne(item),
                ),
                if (type.visual)
                  Builder(
                    builder: (anchor) => MIconButton(
                      size: .sm,
                      tooltip: context.l10n.common.more,
                      icon: const Icon(LucideIcons.ellipsis),
                      onPressed: () => MMenu.show<void>(
                        anchor,
                        entries: host.menu(
                          item,
                          ready: true,
                          besideButtons: true,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
        if (local.isLoading)
          const Center(child: MSpinner())
        else if (file == null) ...[
          const SizedBox(height: 20),
          Row(
            spacing: 8,
            children: [
              Icon(LucideIcons.cloud, color: theme.colors.textMuted),
              Text(
                context.l10n.media.waitingSync,
                style: typo.bodyMedium.emphasized.text,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(context.l10n.media.waitingHint, style: typo.bodySmall.textMuted),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: MButton(
              label: context.l10n.media.checkAgain,
              variant: .tonal,
              icon: const Icon(LucideIcons.refreshCw),
              onPressed: () => host.recheck(item),
            ),
          ),
        ],
        section(context.l10n.media.source),
        MInkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: () {
            if (viewer) {
              Navigator.of(context).pop(item.diaryId);
            } else {
              host.widget.openDiary(item.diaryId);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: .start,
              spacing: 6,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: typo.bodyMedium.emphasized.text,
                      ),
                    ),
                    const Icon(LucideIcons.chevronRight, size: 14),
                  ],
                ),
                Text(
                  formatEditorDateTime(context, item.time),
                  style: typo.bodySmall.textMuted.tabular,
                ),
                if (excerpt.isNotEmpty)
                  Text(
                    excerpt,
                    style: typo.bodyMedium.textMuted,
                    maxLines: viewer ? 5 : 3,
                    overflow: .ellipsis,
                  ),
                if (caption.isNotEmpty)
                  Text(
                    caption,
                    style: typo.bodySmall.textMuted,
                    maxLines: 2,
                    overflow: .ellipsis,
                  ),
              ],
            ),
          ),
        ),
        section(switch (type) {
          .video => context.l10n.media.videoInfo,
          .audio => context.l10n.media.audioInfo,
          _ => context.l10n.media.fileInfo,
        }),
        for (final field in info.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: .start,
              spacing: 8,
              children: [
                SizedBox(
                  width: 72,
                  child: Text(field.key, style: typo.bodySmall.textMuted),
                ),
                Expanded(
                  child: Text(field.value, style: typo.bodySmall.text.tabular),
                ),
              ],
            ),
          ),
        if (viewer && file != null) ...[
          const SizedBox(height: 20),
          open,
          if (type == .image) ...[
            const SizedBox(height: 8),
            MButton(
              variant: .tonal,
              label: context.l10n.media.copyImage,
              icon: const Icon(LucideIcons.copy),
              onPressed: () => host.copy(item),
            ),
          ],
        ],
      ],
    );
    return CustomScrollView(
      key: ValueKey(item.id),
      slivers: [
        if (!viewer)
          SliverToBoxAdapter(
            child: DesktopPaneHeader(
              title: context.l10n.common.details,
              secondary: switch (type) {
                .image => context.l10n.media.typeImage,
                .video => context.l10n.common.video,
                .file => context.l10n.media.typeFile,
                .audio => context.l10n.common.audio,
              },
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, viewer ? 10 : 0, 16, 24),
          sliver: body,
        ),
      ],
    );
  }
}

class _AudioPanel extends StatelessWidget {
  const _AudioPanel({
    required this.host,
    required this.item,
    required this.path,
    required this.duration,
  });
  final _MediaState host;
  final MediaItem item;
  final String path;
  final Duration? duration;
  @override
  Widget build(BuildContext context) {
    final style = context.theme.typography.bodySmall.textMuted.tabular;
    Widget panel(AudioProgress p) {
      final total = p.duration > Duration.zero
          ? p.duration
          : duration ?? Duration.zero;
      final fraction = total.inMilliseconds > 0
          ? (p.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0)
          : 0.0;
      void skip(int s) {
        if (total.inMilliseconds > 0) {
          unawaited(
            host.playAudio(
              item,
              (fraction + s * 1000 / total.inMilliseconds).clamp(0, 1),
            ),
          );
        }
      }

      return MSurface(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            MAudioScrubBar(
              fraction: fraction,
              duration: total,
              onSeek: (v) => host.playAudio(item, v),
            ),
            Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                Text(TimeFormat.mediaDuration(p.position), style: style),
                Text(TimeFormat.mediaDuration(total), style: style),
              ],
            ),
            Row(
              mainAxisAlignment: .center,
              spacing: 12,
              children: [
                MIconButton(
                  icon: const Icon(LucideIcons.rotateCcw),
                  tooltip: context.l10n.media.back(seconds: 10),
                  onPressed: () => skip(-10),
                ),
                MIconButton(
                  tone: .filled,
                  shape: .circle,
                  diameter: 40,
                  tooltip: p.playing
                      ? context.l10n.ui.pause
                      : context.l10n.ui.play,
                  icon: Icon(p.playing ? LucideIcons.pause : LucideIcons.play),
                  onPressed: () => host.playAudio(item),
                ),
                MIconButton(
                  icon: const Icon(LucideIcons.rotateCw),
                  tooltip: context.l10n.media.forward(seconds: 10),
                  onPressed: () => skip(10),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final audio = host.audio;
    return audio == null || audio.path != path
        ? panel(AudioProgress.zero)
        : ValueListenableBuilder(
            valueListenable: audio.progress,
            builder: (_, p, _) => panel(p),
          );
  }
}
