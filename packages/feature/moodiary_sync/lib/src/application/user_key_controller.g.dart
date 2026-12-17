// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_key_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(cloudStatus)
final cloudStatusProvider = CloudStatusProvider._();

final class CloudStatusProvider
    extends
        $FunctionalProvider<
          AsyncValue<CloudState?>,
          CloudState?,
          FutureOr<CloudState?>
        >
    with $FutureModifier<CloudState?>, $FutureProvider<CloudState?> {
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
  $FutureProviderElement<CloudState?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CloudState?> create(Ref ref) {
    return cloudStatus(ref);
  }
}

String _$cloudStatusHash() => r'b429e59e83a87bde27081361052d0165b94c7844';
