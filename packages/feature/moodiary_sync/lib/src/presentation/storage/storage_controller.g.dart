// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'storage_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(storageLocalModelsSupported)
final storageLocalModelsSupportedProvider =
    StorageLocalModelsSupportedProvider._();

final class StorageLocalModelsSupportedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  StorageLocalModelsSupportedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storageLocalModelsSupportedProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storageLocalModelsSupportedHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return storageLocalModelsSupported(ref);
  }
}

String _$storageLocalModelsSupportedHash() =>
    r'0413ff9e94bb4f492ce7605988ff135defb3ac6c';

@ProviderFor(storageReport)
final storageReportProvider = StorageReportProvider._();

final class StorageReportProvider
    extends
        $FunctionalProvider<
          AsyncValue<StorageReport>,
          StorageReport,
          Stream<StorageReport>
        >
    with $FutureModifier<StorageReport>, $StreamProvider<StorageReport> {
  StorageReportProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storageReportProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storageReportHash();

  @$internal
  @override
  $StreamProviderElement<StorageReport> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<StorageReport> create(Ref ref) {
    return storageReport(ref);
  }
}

String _$storageReportHash() => r'b2a6a075b9e04a84e9d717c659ebda2eefbe632f';

/// Rescans keep the last finished report on screen until the new scan completes.

@ProviderFor(StorageDisplayController)
final storageDisplayControllerProvider = StorageDisplayControllerProvider._();

/// Rescans keep the last finished report on screen until the new scan completes.
final class StorageDisplayControllerProvider
    extends $NotifierProvider<StorageDisplayController, StorageDisplay> {
  /// Rescans keep the last finished report on screen until the new scan completes.
  StorageDisplayControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storageDisplayControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storageDisplayControllerHash();

  @$internal
  @override
  StorageDisplayController create() => StorageDisplayController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StorageDisplay value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StorageDisplay>(value),
    );
  }
}

String _$storageDisplayControllerHash() =>
    r'c054ac689c673cc0f2176125754209211d78d359';

/// Rescans keep the last finished report on screen until the new scan completes.

abstract class _$StorageDisplayController extends $Notifier<StorageDisplay> {
  StorageDisplay build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StorageDisplay, StorageDisplay>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StorageDisplay, StorageDisplay>,
              StorageDisplay,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(StorageSelection)
final storageSelectionProvider = StorageSelectionProvider._();

final class StorageSelectionProvider
    extends $NotifierProvider<StorageSelection, StorageSelectionState> {
  StorageSelectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storageSelectionProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storageSelectionHash();

  @$internal
  @override
  StorageSelection create() => StorageSelection();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(StorageSelectionState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<StorageSelectionState>(value),
    );
  }
}

String _$storageSelectionHash() => r'e2f238a548d5bb5747000bac157292a64d807fae';

abstract class _$StorageSelection extends $Notifier<StorageSelectionState> {
  StorageSelectionState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<StorageSelectionState, StorageSelectionState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<StorageSelectionState, StorageSelectionState>,
              StorageSelectionState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
