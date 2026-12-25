// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_assistant.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(deviceAssistant)
final deviceAssistantProvider = DeviceAssistantProvider._();

final class DeviceAssistantProvider
    extends
        $FunctionalProvider<
          DeviceAssistant?,
          DeviceAssistant?,
          DeviceAssistant?
        >
    with $Provider<DeviceAssistant?> {
  DeviceAssistantProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deviceAssistantProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceAssistantHash();

  @$internal
  @override
  $ProviderElement<DeviceAssistant?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeviceAssistant? create(Ref ref) {
    return deviceAssistant(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeviceAssistant? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeviceAssistant?>(value),
    );
  }
}

String _$deviceAssistantHash() => r'2c71699562345b11cff2addfafe96add341f95b8';
