// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_ai_startup.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(_watchModels)
final _watchModelsProvider = _WatchModelsProvider._();

final class _WatchModelsProvider extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  _WatchModelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'_watchModelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$_watchModelsHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return _watchModels(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$_watchModelsHash() => r'1911e64beab2720f1951347d802336ba6ecc9c5e';
