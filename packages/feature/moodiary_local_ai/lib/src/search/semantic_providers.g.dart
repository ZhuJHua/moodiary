// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'semantic_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(embedIndexService)
final embedIndexServiceProvider = EmbedIndexServiceProvider._();

final class EmbedIndexServiceProvider
    extends
        $FunctionalProvider<
          EmbedIndexService?,
          EmbedIndexService?,
          EmbedIndexService?
        >
    with $Provider<EmbedIndexService?> {
  EmbedIndexServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'embedIndexServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$embedIndexServiceHash();

  @$internal
  @override
  $ProviderElement<EmbedIndexService?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EmbedIndexService? create(Ref ref) {
    return embedIndexService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmbedIndexService? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmbedIndexService?>(value),
    );
  }
}

String _$embedIndexServiceHash() => r'5e24ffbde8a2c07f41aa32bd6bd00f377254aab0';

/// Backfill percentage, or null while idle.

@ProviderFor(indexingPercent)
final indexingPercentProvider = IndexingPercentProvider._();

/// Backfill percentage, or null while idle.

final class IndexingPercentProvider
    extends $FunctionalProvider<int?, int?, int?>
    with $Provider<int?> {
  /// Backfill percentage, or null while idle.
  IndexingPercentProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'indexingPercentProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$indexingPercentHash();

  @$internal
  @override
  $ProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int? create(Ref ref) {
    return indexingPercent(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int?>(value),
    );
  }
}

String _$indexingPercentHash() => r'02a81c89ba97e0943e02592ccd0789fac3b9c571';

@ProviderFor(embedQueueWatcher)
final embedQueueWatcherProvider = EmbedQueueWatcherProvider._();

final class EmbedQueueWatcherProvider
    extends
        $FunctionalProvider<
          EmbedQueueWatcher?,
          EmbedQueueWatcher?,
          EmbedQueueWatcher?
        >
    with $Provider<EmbedQueueWatcher?> {
  EmbedQueueWatcherProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'embedQueueWatcherProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$embedQueueWatcherHash();

  @$internal
  @override
  $ProviderElement<EmbedQueueWatcher?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  EmbedQueueWatcher? create(Ref ref) {
    return embedQueueWatcher(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(EmbedQueueWatcher? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<EmbedQueueWatcher?>(value),
    );
  }
}

String _$embedQueueWatcherHash() => r'13ba508144dfd831a50a74fff3ceb26b5ecdc260';

@ProviderFor(hybridSearch)
final hybridSearchProvider = HybridSearchProvider._();

final class HybridSearchProvider
    extends $FunctionalProvider<HybridSearch?, HybridSearch?, HybridSearch?>
    with $Provider<HybridSearch?> {
  HybridSearchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hybridSearchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hybridSearchHash();

  @$internal
  @override
  $ProviderElement<HybridSearch?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  HybridSearch? create(Ref ref) {
    return hybridSearch(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HybridSearch? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HybridSearch?>(value),
    );
  }
}

String _$hybridSearchHash() => r'da5eadbfe493a15ce2a090345158dc4a77fa8206';
