// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_assistant.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The assistant that runs on this device. Apps that do not bind it offer
/// cloud providers only.

@ProviderFor(localAssistant)
final localAssistantProvider = LocalAssistantProvider._();

/// The assistant that runs on this device. Apps that do not bind it offer
/// cloud providers only.

final class LocalAssistantProvider
    extends
        $FunctionalProvider<
          AssistantBackend?,
          AssistantBackend?,
          AssistantBackend?
        >
    with $Provider<AssistantBackend?> {
  /// The assistant that runs on this device. Apps that do not bind it offer
  /// cloud providers only.
  LocalAssistantProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localAssistantProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localAssistantHash();

  @$internal
  @override
  $ProviderElement<AssistantBackend?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AssistantBackend? create(Ref ref) {
    return localAssistant(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AssistantBackend? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AssistantBackend?>(value),
    );
  }
}

String _$localAssistantHash() => r'756e30dd4de304299361edc3d1e652a3934ebee5';
