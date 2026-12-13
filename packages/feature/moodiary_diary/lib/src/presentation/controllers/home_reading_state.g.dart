// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_reading_state.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HomeReadingStateController)
final homeReadingStateControllerProvider =
    HomeReadingStateControllerProvider._();

final class HomeReadingStateControllerProvider
    extends $NotifierProvider<HomeReadingStateController, HomeReadingState> {
  HomeReadingStateControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeReadingStateControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeReadingStateControllerHash();

  @$internal
  @override
  HomeReadingStateController create() => HomeReadingStateController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HomeReadingState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HomeReadingState>(value),
    );
  }
}

String _$homeReadingStateControllerHash() =>
    r'f5d4c2d064e4439de7c0ac5a8ece13951c5c29f5';

abstract class _$HomeReadingStateController
    extends $Notifier<HomeReadingState> {
  HomeReadingState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HomeReadingState, HomeReadingState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HomeReadingState, HomeReadingState>,
              HomeReadingState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
