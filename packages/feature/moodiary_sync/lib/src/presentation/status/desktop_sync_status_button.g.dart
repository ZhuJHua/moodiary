// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'desktop_sync_status_button.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncNetworkConnected)
final syncNetworkConnectedProvider = SyncNetworkConnectedProvider._();

final class SyncNetworkConnectedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  SyncNetworkConnectedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncNetworkConnectedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncNetworkConnectedHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return syncNetworkConnected(ref);
  }
}

String _$syncNetworkConnectedHash() =>
    r'7623aeffaba2f19e792d29234d9e64a293352b95';
