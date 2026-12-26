// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_models.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(physicalMemory)
final physicalMemoryProvider = PhysicalMemoryProvider._();

final class PhysicalMemoryProvider
    extends $FunctionalProvider<AsyncValue<int?>, int?, FutureOr<int?>>
    with $FutureModifier<int?>, $FutureProvider<int?> {
  PhysicalMemoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'physicalMemoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$physicalMemoryHash();

  @$internal
  @override
  $FutureProviderElement<int?> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<int?> create(Ref ref) {
    return physicalMemory(ref);
  }
}

String _$physicalMemoryHash() => r'70e84df071536b7ec10a89c1cf20a22311abcf84';

/// `fast_llama` is built for arm64 only.

@ProviderFor(localModelsSupported)
final localModelsSupportedProvider = LocalModelsSupportedProvider._();

/// `fast_llama` is built for arm64 only.

final class LocalModelsSupportedProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// `fast_llama` is built for arm64 only.
  LocalModelsSupportedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localModelsSupportedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localModelsSupportedHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return localModelsSupported(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$localModelsSupportedHash() =>
    r'3112babe44ef4afcacdb07094a23a2caf21cfd55';
