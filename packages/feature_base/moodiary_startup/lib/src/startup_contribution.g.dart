// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'startup_contribution.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(startupContributions)
final startupContributionsProvider = StartupContributionsProvider._();

final class StartupContributionsProvider
    extends
        $FunctionalProvider<
          List<StartupContribution>,
          List<StartupContribution>,
          List<StartupContribution>
        >
    with $Provider<List<StartupContribution>> {
  StartupContributionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'startupContributionsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$startupContributionsHash();

  @$internal
  @override
  $ProviderElement<List<StartupContribution>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<StartupContribution> create(Ref ref) {
    return startupContributions(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<StartupContribution> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<StartupContribution>>(value),
    );
  }
}

String _$startupContributionsHash() =>
    r'3eaa6c52331b840d725214ddf1c6a0a55f5f0866';
