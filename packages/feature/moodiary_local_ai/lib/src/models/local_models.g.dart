// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_models.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(localHardware)
final localHardwareProvider = LocalHardwareProvider._();

final class LocalHardwareProvider
    extends
        $FunctionalProvider<
          AsyncValue<LocalHardware?>,
          LocalHardware?,
          FutureOr<LocalHardware?>
        >
    with $FutureModifier<LocalHardware?>, $FutureProvider<LocalHardware?> {
  LocalHardwareProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localHardwareProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localHardwareHash();

  @$internal
  @override
  $FutureProviderElement<LocalHardware?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LocalHardware?> create(Ref ref) {
    return localHardware(ref);
  }
}

String _$localHardwareHash() => r'5cac0bfc75c3576edf99cc33edfc300574933888';

@ProviderFor(localModelsSupported)
final localModelsSupportedProvider = LocalModelsSupportedProvider._();

final class LocalModelsSupportedProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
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
    r'039127eeb5235e3e20e462db1bcaa94f0430d1b9';
