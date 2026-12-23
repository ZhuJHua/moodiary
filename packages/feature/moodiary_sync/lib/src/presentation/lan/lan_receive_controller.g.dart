// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lan_receive_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(lanReceiverFactory)
final lanReceiverFactoryProvider = LanReceiverFactoryProvider._();

final class LanReceiverFactoryProvider
    extends
        $FunctionalProvider<
          LanReceiverFactory,
          LanReceiverFactory,
          LanReceiverFactory
        >
    with $Provider<LanReceiverFactory> {
  LanReceiverFactoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lanReceiverFactoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lanReceiverFactoryHash();

  @$internal
  @override
  $ProviderElement<LanReceiverFactory> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  LanReceiverFactory create(Ref ref) {
    return lanReceiverFactory(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LanReceiverFactory value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LanReceiverFactory>(value),
    );
  }
}

String _$lanReceiverFactoryHash() =>
    r'f4dde19f7dbf58f9fcc94e83ce4a22e744fec51a';
