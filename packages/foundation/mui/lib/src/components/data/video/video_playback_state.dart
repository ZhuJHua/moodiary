import 'package:flutter/foundation.dart';

@immutable
sealed class VideoSource {
  const VideoSource();

  const factory VideoSource.file(String path) = VideoFileSource;
  const factory VideoSource.network(Uri uri) = VideoNetworkSource;

  factory VideoSource.fromPath(String path) =>
      path.startsWith('http://') || path.startsWith('https://')
      ? VideoSource.network(Uri.parse(path))
      : VideoSource.file(path);
}

final class VideoFileSource extends VideoSource {
  final String path;

  const VideoFileSource(this.path);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is VideoFileSource && other.path == path;

  @override
  int get hashCode => Object.hash(runtimeType, path);
}

final class VideoNetworkSource extends VideoSource {
  final Uri uri;
  const VideoNetworkSource(this.uri);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is VideoNetworkSource && other.uri == uri;

  @override
  int get hashCode => Object.hash(runtimeType, uri);
}

@immutable
sealed class VideoPlaybackState {
  const VideoPlaybackState();

  bool get isPlayIntent => switch (this) {
    VideoPlaying() => true,
    VideoBuffering(:final resumeIntent) => resumeIntent,
    VideoSeeking(:final resumeIntent) => resumeIntent,
    _ => false,
  };

  bool get isInitialized => switch (this) {
    VideoReady() ||
    VideoPlaying() ||
    VideoBuffering() ||
    VideoPaused() ||
    VideoSeeking() ||
    VideoCompleted() => true,
    _ => false,
  };

  bool get acceptsCommands => isInitialized;

  bool get isBusy => this is VideoInitializing || this is VideoBuffering;
}

final class VideoIdle extends VideoPlaybackState {
  const VideoIdle();

  @override
  bool operator ==(Object other) => other is VideoIdle;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class VideoInitializing extends VideoPlaybackState {
  final int attempt;

  const VideoInitializing({required this.attempt});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoInitializing && other.attempt == attempt;

  @override
  int get hashCode => Object.hash(runtimeType, attempt);
}

final class VideoReady extends VideoPlaybackState {
  const VideoReady();

  @override
  bool operator ==(Object other) => other is VideoReady;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class VideoPlaying extends VideoPlaybackState {
  const VideoPlaying();

  @override
  bool operator ==(Object other) => other is VideoPlaying;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class VideoBuffering extends VideoPlaybackState {
  final bool resumeIntent;

  const VideoBuffering({required this.resumeIntent});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoBuffering && other.resumeIntent == resumeIntent;

  @override
  int get hashCode => Object.hash(runtimeType, resumeIntent);
}

final class VideoPaused extends VideoPlaybackState {
  const VideoPaused();

  @override
  bool operator ==(Object other) => other is VideoPaused;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class VideoSeeking extends VideoPlaybackState {
  final Duration target;
  final bool resumeIntent;

  final bool scrubbing;

  const VideoSeeking({
    required this.target,
    required this.resumeIntent,
    required this.scrubbing,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoSeeking &&
          other.target == target &&
          other.resumeIntent == resumeIntent &&
          other.scrubbing == scrubbing;

  @override
  int get hashCode => Object.hash(runtimeType, target, resumeIntent, scrubbing);
}

final class VideoCompleted extends VideoPlaybackState {
  const VideoCompleted();

  @override
  bool operator ==(Object other) => other is VideoCompleted;

  @override
  int get hashCode => runtimeType.hashCode;
}

enum VideoErrorKind { initialize, playback }

final class VideoError extends VideoPlaybackState {
  final VideoErrorKind kind;

  final String message;

  final Duration resumeFrom;

  final bool canRetry;
  final int attempt;

  const VideoError({
    required this.kind,
    required this.message,
    required this.resumeFrom,
    required this.canRetry,
    required this.attempt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoError &&
          other.kind == kind &&
          other.message == message &&
          other.resumeFrom == resumeFrom &&
          other.canRetry == canRetry &&
          other.attempt == attempt;

  @override
  int get hashCode =>
      Object.hash(runtimeType, kind, message, resumeFrom, canRetry, attempt);
}

final class VideoDisposed extends VideoPlaybackState {
  const VideoDisposed();

  @override
  bool operator ==(Object other) => other is VideoDisposed;

  @override
  int get hashCode => runtimeType.hashCode;
}

@immutable
class VideoProgress {
  final Duration position;
  final Duration duration;

  final bool draft;

  const VideoProgress({
    required this.position,
    required this.duration,
    required this.draft,
  });

  bool get hasKnownDuration => duration > Duration.zero;

  bool get canSeek => hasKnownDuration;

  double? get fraction => hasKnownDuration
      ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
      : null;

  static const zero = VideoProgress(
    position: .zero,
    duration: .zero,
    draft: false,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoProgress &&
          other.runtimeType == runtimeType &&
          other.position == position &&
          other.duration == duration &&
          other.draft == draft;

  @override
  int get hashCode => Object.hash(position, duration, draft);
}

@immutable
class VideoGeometry {
  final int generation;

  final double? naturalAspect;

  const VideoGeometry({required this.generation, required this.naturalAspect});

  bool get isPortrait => naturalAspect != null && naturalAspect! <= 1.0;

  static const unknown = VideoGeometry(generation: 0, naturalAspect: null);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoGeometry &&
          other.runtimeType == runtimeType &&
          other.generation == generation &&
          other.naturalAspect == naturalAspect;

  @override
  int get hashCode => Object.hash(generation, naturalAspect);
}

@immutable
class VideoPlaybackSettings {
  final double volume;

  final double speed;

  final bool looping;

  const VideoPlaybackSettings({
    required this.volume,
    required this.speed,
    required this.looping,
  });

  VideoPlaybackSettings copyWith({
    double? volume,
    double? speed,
    bool? looping,
  }) => VideoPlaybackSettings(
    volume: volume ?? this.volume,
    speed: speed ?? this.speed,
    looping: looping ?? this.looping,
  );

  static const initial = VideoPlaybackSettings(
    volume: 1.0,
    speed: 1.0,
    looping: false,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VideoPlaybackSettings &&
          other.runtimeType == runtimeType &&
          other.volume == volume &&
          other.speed == speed &&
          other.looping == looping;

  @override
  int get hashCode => Object.hash(volume, speed, looping);
}
