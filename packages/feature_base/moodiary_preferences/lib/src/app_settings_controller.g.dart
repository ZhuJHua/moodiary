// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_settings_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(EffectiveDensity)
final effectiveDensityProvider = EffectiveDensityProvider._();

final class EffectiveDensityProvider
    extends $NotifierProvider<EffectiveDensity, MuiDensity> {
  EffectiveDensityProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'effectiveDensityProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$effectiveDensityHash();

  @$internal
  @override
  EffectiveDensity create() => EffectiveDensity();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MuiDensity value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MuiDensity>(value),
    );
  }
}

String _$effectiveDensityHash() => r'95964bf6e0b26f5ea9f8291a60345a773505b2b6';

abstract class _$EffectiveDensity extends $Notifier<MuiDensity> {
  MuiDensity build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MuiDensity, MuiDensity>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MuiDensity, MuiDensity>,
              MuiDensity,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(AppSettingsController)
final appSettingsControllerProvider = AppSettingsControllerProvider._();

final class AppSettingsControllerProvider
    extends $NotifierProvider<AppSettingsController, AppSettings> {
  AppSettingsControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appSettingsControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appSettingsControllerHash();

  @$internal
  @override
  AppSettingsController create() => AppSettingsController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppSettings>(value),
    );
  }
}

String _$appSettingsControllerHash() =>
    r'664fbdd22526b1c4c397c535c6e3af96732d000e';

abstract class _$AppSettingsController extends $Notifier<AppSettings> {
  AppSettings build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AppSettings, AppSettings>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AppSettings, AppSettings>,
              AppSettings,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
