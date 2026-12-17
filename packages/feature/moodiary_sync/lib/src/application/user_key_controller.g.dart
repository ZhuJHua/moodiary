// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_key_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(CloudStatus)
final cloudStatusProvider = CloudStatusProvider._();

final class CloudStatusProvider
    extends $AsyncNotifierProvider<CloudStatus, CloudState?> {
  CloudStatusProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cloudStatusProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cloudStatusHash();

  @$internal
  @override
  CloudStatus create() => CloudStatus();
}

String _$cloudStatusHash() => r'ad298541030feae5735d8871076ceecdf3540446';

abstract class _$CloudStatus extends $AsyncNotifier<CloudState?> {
  FutureOr<CloudState?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<CloudState?>, CloudState?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<CloudState?>, CloudState?>,
              AsyncValue<CloudState?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(hasLocalDek)
final hasLocalDekProvider = HasLocalDekProvider._();

final class HasLocalDekProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  HasLocalDekProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'hasLocalDekProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$hasLocalDekHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return hasLocalDek(ref);
  }
}

String _$hasLocalDekHash() => r'54e1f947984d1f781956c8fb3e85dce1429e7c06';
