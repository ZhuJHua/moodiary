// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'model_store.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(modelStore)
final modelStoreProvider = ModelStoreProvider._();

final class ModelStoreProvider
    extends $FunctionalProvider<ModelStore, ModelStore, ModelStore>
    with $Provider<ModelStore> {
  ModelStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'modelStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$modelStoreHash();

  @$internal
  @override
  $ProviderElement<ModelStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ModelStore create(Ref ref) {
    return modelStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ModelStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ModelStore>(value),
    );
  }
}

String _$modelStoreHash() => r'8dd0296b7b0088cf4920c5e5f72e127ddff6a07a';

@ProviderFor(localModels)
final localModelsProvider = LocalModelsProvider._();

final class LocalModelsProvider
    extends $FunctionalProvider<ModelStore?, ModelStore?, ModelStore?>
    with $Provider<ModelStore?> {
  LocalModelsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localModelsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localModelsHash();

  @$internal
  @override
  $ProviderElement<ModelStore?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ModelStore? create(Ref ref) {
    return localModels(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ModelStore? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ModelStore?>(value),
    );
  }
}

String _$localModelsHash() => r'871f1f0b63d5f71f5acaeb22fd2f49422aa984aa';

@ProviderFor(mlPort)
final mlPortProvider = MlPortProvider._();

final class MlPortProvider extends $FunctionalProvider<MlPort, MlPort, MlPort>
    with $Provider<MlPort> {
  MlPortProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mlPortProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mlPortHash();

  @$internal
  @override
  $ProviderElement<MlPort> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MlPort create(Ref ref) {
    return mlPort(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MlPort value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MlPort>(value),
    );
  }
}

String _$mlPortHash() => r'bde6bbfe441d8e97c44d4f8d43408692d8b4c928';
