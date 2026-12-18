// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_metadata.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(mediaSource)
final mediaSourceProvider = MediaSourceFamily._();

final class MediaSourceProvider
    extends
        $FunctionalProvider<
          AsyncValue<DiarySummary?>,
          DiarySummary?,
          FutureOr<DiarySummary?>
        >
    with $FutureModifier<DiarySummary?>, $FutureProvider<DiarySummary?> {
  MediaSourceProvider._({
    required MediaSourceFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'mediaSourceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$mediaSourceHash();

  @override
  String toString() {
    return r'mediaSourceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<DiarySummary?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DiarySummary?> create(Ref ref) {
    final argument = this.argument as String;
    return mediaSource(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is MediaSourceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$mediaSourceHash() => r'fd737f56951ae91fbf47be6037375e77e5b92a07';

final class MediaSourceFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<DiarySummary?>, String> {
  MediaSourceFamily._()
    : super(
        retry: null,
        name: r'mediaSourceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  MediaSourceProvider call(String id) =>
      MediaSourceProvider._(argument: id, from: this);

  @override
  String toString() => r'mediaSourceProvider';
}

@ProviderFor(localMedia)
final localMediaProvider = LocalMediaFamily._();

final class LocalMediaProvider
    extends
        $FunctionalProvider<
          AsyncValue<LocalMedia?>,
          LocalMedia?,
          FutureOr<LocalMedia?>
        >
    with $FutureModifier<LocalMedia?>, $FutureProvider<LocalMedia?> {
  LocalMediaProvider._({
    required LocalMediaFamily super.from,
    required (MediaType, String) super.argument,
  }) : super(
         retry: null,
         name: r'localMediaProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$localMediaHash();

  @override
  String toString() {
    return r'localMediaProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<LocalMedia?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LocalMedia?> create(Ref ref) {
    final argument = this.argument as (MediaType, String);
    return localMedia(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is LocalMediaProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$localMediaHash() => r'ae1d407a3c22d167890cb2f3945c92853bb04c86';

final class LocalMediaFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<LocalMedia?>, (MediaType, String)> {
  LocalMediaFamily._()
    : super(
        retry: null,
        name: r'localMediaProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LocalMediaProvider call(MediaType type, String name) =>
      LocalMediaProvider._(argument: (type, name), from: this);

  @override
  String toString() => r'localMediaProvider';
}

@ProviderFor(visualInfo)
final visualInfoProvider = VisualInfoFamily._();

final class VisualInfoProvider
    extends
        $FunctionalProvider<
          AsyncValue<VisualInfo?>,
          VisualInfo?,
          FutureOr<VisualInfo?>
        >
    with $FutureModifier<VisualInfo?>, $FutureProvider<VisualInfo?> {
  VisualInfoProvider._({
    required VisualInfoFamily super.from,
    required (MediaType, String) super.argument,
  }) : super(
         retry: null,
         name: r'visualInfoProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$visualInfoHash();

  @override
  String toString() {
    return r'visualInfoProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<VisualInfo?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<VisualInfo?> create(Ref ref) {
    final argument = this.argument as (MediaType, String);
    return visualInfo(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is VisualInfoProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$visualInfoHash() => r'8d5aa607782d1172460084a5c32fa68e1461c408';

final class VisualInfoFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<VisualInfo?>, (MediaType, String)> {
  VisualInfoFamily._()
    : super(
        retry: null,
        name: r'visualInfoProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  VisualInfoProvider call(MediaType type, String name) =>
      VisualInfoProvider._(argument: (type, name), from: this);

  @override
  String toString() => r'visualInfoProvider';
}
