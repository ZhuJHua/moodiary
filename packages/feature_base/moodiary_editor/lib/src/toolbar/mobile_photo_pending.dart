import 'dart:io';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../application/photo_imports.dart';

class MobilePhotoPending extends StatelessWidget {
  const MobilePhotoPending({
    super.key,
    required this.queue,
    required this.library,
  });
  final PhotoImports queue;
  final PhotoLibrary library;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: queue,
    builder: (context, _) {
      final jobs = queue.visible.toList();
      if (jobs.isEmpty) return const SizedBox.shrink();
      final theme = context.theme;
      final c = theme.colors;
      final t = context.l10n;
      return SizedBox(
        height: 76,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          primary: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          itemCount: jobs.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final job = jobs[i];
            final label =
                job.error?.messageFor(t) ??
                (job.cloud ? t.picker.cloud : t.picker.importing);
            final failed = job.error != null;
            return DecoratedBox(
              decoration: MuiShape.decoration(
                color: c.raised,
                shadows: theme.elevations.low,
                borderRadius: BorderRadius.circular(
                  theme.containerRadius(.group),
                ),
                side: BorderSide(color: c.border),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  spacing: 6,
                  children: [
                    SizedBox.square(
                      dimension: 48,
                      child: MClip.circular(
                        radius: MuiRadius.insideValue(
                          theme.containerRadius(.group),
                          6,
                        ),
                        child: switch (job.asset) {
                          MobileSystemPhoto(isVideo: true) => const Icon(
                            LucideIcons.video,
                          ),
                          MobileSystemPhoto(:final file) => Image.file(
                            File(file.path),
                            cacheWidth: 192,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(LucideIcons.imageOff),
                          ),
                          _ => Image(
                            image: PhotoThumbnail(library, job.asset, 192),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(LucideIcons.imageOff),
                          ),
                        },
                      ),
                    ),
                    SizedBox(
                      width: 120,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 4,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: 168,
                                child: Text(
                                  label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.typography.labelLarge.withColor(
                                    failed ? c.danger.text : c.text,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (!failed) MProgressBar(value: job.progress),
                        ],
                      ),
                    ),
                    if (failed)
                      SizedBox.square(
                        dimension: 44,
                        child: MIconButton(
                          tooltip: t.common.retry,
                          icon: const Icon(LucideIcons.rotateCw),
                          onPressed: () => queue.retry(job),
                        ),
                      ),
                    SizedBox.square(
                      dimension: 44,
                      child: MIconButton(
                        tooltip: failed ? t.picker.remove : t.common.cancel,
                        icon: const Icon(LucideIcons.x),
                        onPressed: () => queue.remove(job),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
