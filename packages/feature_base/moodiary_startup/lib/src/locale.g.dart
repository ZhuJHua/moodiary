// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'locale.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The app language: the stored choice, or the best match for the system's
/// preferred languages. Keeps the process-wide [AppLocaleController] in step.

@ProviderFor(appLocale)
final appLocaleProvider = AppLocaleProvider._();

/// The app language: the stored choice, or the best match for the system's
/// preferred languages. Keeps the process-wide [AppLocaleController] in step.

final class AppLocaleProvider
    extends $FunctionalProvider<AppLocale, AppLocale, AppLocale>
    with $Provider<AppLocale> {
  /// The app language: the stored choice, or the best match for the system's
  /// preferred languages. Keeps the process-wide [AppLocaleController] in step.
  AppLocaleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appLocaleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appLocaleHash();

  @$internal
  @override
  $ProviderElement<AppLocale> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppLocale create(Ref ref) {
    return appLocale(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppLocale value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppLocale>(value),
    );
  }
}

String _$appLocaleHash() => r'303854fe4b29a4a815d98cb7e0636d332d2581c6';
