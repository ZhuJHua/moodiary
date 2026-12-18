import 'dart:async';
import 'dart:io';

import 'package:fast_image/fast_image.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'media_metadata.g.dart';

@riverpod
Future<DiarySummary?> mediaSource(Ref ref, String id) async {
  final repo = ref.watch(diaryRepositoryProvider);
  final sub = repo.diaryEvents.listen((event) {
    final changed = switch (event) {
      DiaryCreated(:final diary) || DiaryUpdated(:final diary) => diary.id,
      DiaryDeleted(:final id) => id,
    };
    if (changed == id) ref.invalidateSelf();
  });
  ref.onDispose(sub.cancel);
  final diary = await repo.getDiaryByBusinessId(id);
  return diary == null ? null : diarySummaryFromDiary(diary);
}

typedef LocalMedia = ({File file, int bytes, DateTime modified});

@riverpod
Future<LocalMedia?> localMedia(Ref ref, MediaType type, String name) async {
  if (!AttachmentLauncher.isValidName(name)) return null;
  final file = File(AppFiles.getRealPath(type.value, name));
  final stat = await file.stat();
  if (stat.type != FileSystemEntityType.file) return null;
  return (file: file, bytes: stat.size, modified: stat.modified);
}

typedef VisualInfo = ({int width, int height, Duration? duration});

// Limit native players to one temporary probe even when a whole grid mounts.
Future<void>? _lastProbe;

@riverpod
Future<VisualInfo?> visualInfo(Ref ref, MediaType type, String name) async {
  final local = await ref.watch(localMediaProvider(type, name).future);
  if (local == null || !ref.mounted) return null;
  final path = local.file.path;
  if (type == .image) {
    final probe = await FastImageCodec.probe(filePath: path);
    return (width: probe.width, height: probe.height, duration: null);
  }
  final factory = ref.watch(videoPlayerPortFactoryProvider);
  final previous = _lastProbe;
  final done = Completer<void>();
  _lastProbe = done.future;
  await previous;
  try {
    if (!ref.mounted) return null;
    final port = factory(VideoSource.file(path));
    try {
      await port.initialize().timeout(const Duration(seconds: 12));
      final s = port.snapshot;
      final rotate = s.rotationDegrees % 180 == 90;
      return (
        width: rotate ? s.height : s.width,
        height: rotate ? s.width : s.height,
        duration: s.duration,
      );
    } finally {
      // A native creation failure can leave dispose waiting on creation forever.
      // Keep cleanup running for a late platform reply without blocking the queue.
      await port.dispose().timeout(
        const Duration(seconds: 2),
        onTimeout: () {},
      );
    }
  } finally {
    if (identical(_lastProbe, done.future)) _lastProbe = null;
    done.complete();
  }
}
