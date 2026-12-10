// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_catalog_reconciler.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HomeCatalogReconciler)
final homeCatalogReconcilerProvider = HomeCatalogReconcilerProvider._();

final class HomeCatalogReconcilerProvider
    extends $NotifierProvider<HomeCatalogReconciler, void> {
  HomeCatalogReconcilerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeCatalogReconcilerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeCatalogReconcilerHash();

  @$internal
  @override
  HomeCatalogReconciler create() => HomeCatalogReconciler();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$homeCatalogReconcilerHash() =>
    r'f056062834925113e026dcd56de550ffec70b3af';

abstract class _$HomeCatalogReconciler extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
