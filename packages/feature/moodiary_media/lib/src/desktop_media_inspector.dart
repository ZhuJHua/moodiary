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
    final t = context.l10n;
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
    final photoCount = source != null && source.moreVisualCount == 0
        ? source.visualMedia.where((entry) => !entry.isVideo).length
        : 0;
    final caption = [
      if (source?.mood case final mood?) mood.label(context),
      if (weather != null) ?ManualWeather.fromCode(weather)?.label(context),
      if (place != null) ?ref.watch(placeByIdProvider(place))?.name,
      if (type == .image && photoCount > 0)
        t.media.imageCount(count: photoCount),
    ].join(' · ');
    final title = _sourceTitle(context, source);
    final text = source?.contentPreview.trim() ?? '';
    final excerpt = text.startsWith(title)
        ? text.substring(title.length).trim()
        : text;
    final radius = theme.containerRadius(.group);
    final open = MButton(
      variant: .tonal,
      size: .sm,
      label: t.media.openWith,
      icon: const Icon(LucideIcons.externalLink, size: 15),
      onPressed: () => host.openWith(item),
    );
    final info = <String, String>{
      t.desktop.dateLabel: TimeFormat.longDateTime(item.time),
      if (duration != null && duration > Duration.zero)
        t.media.duration: TimeFormat.mediaDuration(duration),
      if (visual != null && visual.width > 0 && visual.height > 0)
        t.ui.imageBrowserInfoResolution: '${visual.width} × ${visual.height}',
      if (file != null) t.ui.imageBrowserInfoSize: _size(file.bytes),
      if (item.extension.isNotEmpty)
        t.ui.imageBrowserInfoFormat: item.extension,
      if (file == null && !local.isLoading) t.media.status: t.media.waitingSync,
      (type.visual ? t.common.fileName : t.media.storedName): item.fileName,
      if (viewer && file != null)
        t.ui.imageBrowserInfoModified: TimeFormat.listDateTime(file.modified),
    };
    Widget section(String label) => Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 10),
      child: Text(label, style: typo.bodySmall.emphasized.textMuted),
    );
    return ListView(
      key: ValueKey(item.id),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        if (!viewer) ...[
          Row(
            children: [
              Text(
                t.desktop.detailsTitle,
                style: typo.titleMedium.emphasized.text,
              ),
              const SizedBox(width: 8),
              Text(switch (type) {
                .image => t.media.typeImage,
                .video => t.common.video,
                .file => t.media.typeFile,
                .audio => t.common.audio,
              }, style: typo.bodySmall.textMuted),
              const Spacer(),
              if (host.widget.hideDetails != null)
                MIconButton(
                  size: .sm,
                  icon: const Icon(LucideIcons.panelRightClose),
                  tooltip: t.desktop.detailsPane,
                  onPressed: host.widget.hideDetails,
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (type.visual && file != null)
            AspectRatio(
              aspectRatio: type == .video ? 16 / 9 : 3 / 2,
              child: MInkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: () => host.openItem(item),
                child: Stack(
                  fit: .expand,
                  children: [
                    _Thumbnail(item: item, type: type),
                    if (type == .image)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: theme.colors.scrim.withValues(alpha: .58),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            child: Text(
                              t.media.spaceHint,
                              style: typo.labelMedium.withColor(
                                theme.colors.onMedia,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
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
                      tooltip: t.media.rename,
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
                    label: type == .image ? t.media.view : t.media.playVideo,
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
                  variant: .tonal,
                  label: t.media.exportOne,
                  icon: const Icon(LucideIcons.download, size: 14),
                  onPressed: () => host.exportOne(item),
                ),
                if (type.visual)
                  Builder(
                    builder: (anchor) => MIconButton(
                      tooltip: t.common.more,
                      icon: const Icon(LucideIcons.ellipsis),
                      onPressed: () => MMenu.show<void>(
                        anchor,
                        entries: host.menu(item, ready: true),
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
              Text(t.media.waitingSync, style: typo.bodyMedium.emphasized.text),
            ],
          ),
          const SizedBox(height: 8),
          Text(t.media.waitingHint, style: typo.bodySmall.textMuted),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: MButton(
              label: t.media.checkAgain,
              variant: .tonal,
              icon: const Icon(LucideIcons.refreshCw),
              onPressed: () => host.recheck(item),
            ),
          ),
        ],
        section(t.media.source),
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
                    Text(
                      TimeFormat.compactDateTime(item.time),
                      style: typo.bodySmall.textMuted.tabular,
                    ),
                    const Icon(LucideIcons.chevronRight, size: 14),
                  ],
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
          .video => t.media.videoInfo,
          .audio => t.media.audioInfo,
          _ => t.media.fileInfo,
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
              label: t.media.copyImage,
              icon: const Icon(LucideIcons.copy),
              onPressed: () => host.copy(item),
            ),
          ],
        ],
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
    final t = context.l10n;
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
                  tooltip: t.media.back(seconds: 10),
                  onPressed: () => skip(-10),
                ),
                MIconButton(
                  tone: .filled,
                  shape: .circle,
                  diameter: 40,
                  tooltip: p.playing ? t.ui.pause : t.ui.play,
                  icon: Icon(p.playing ? LucideIcons.pause : LucideIcons.play),
                  onPressed: () => host.playAudio(item),
                ),
                MIconButton(
                  icon: const Icon(LucideIcons.rotateCw),
                  tooltip: t.media.forward(seconds: 10),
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
