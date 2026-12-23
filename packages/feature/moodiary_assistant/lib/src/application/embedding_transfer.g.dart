// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'embedding_transfer.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Progress and cancellation remain available after the picker is dismissed.

@ProviderFor(EmbeddingTransfer)
final embeddingTransferProvider = EmbeddingTransferProvider._();

/// Progress and cancellation remain available after the picker is dismissed.
final class EmbeddingTransferProvider
    extends $NotifierProvider<EmbeddingTransfer, DownloadProgress?> {
  /// Progress and cancellation remain available after the picker is dismissed.
  EmbeddingTransferProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'embeddingTransferProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$embeddingTransferHash();

  @$internal
  @override
  EmbeddingTransfer create() => EmbeddingTransfer();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DownloadProgress? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DownloadProgress?>(value),
    );
  }
}

String _$embeddingTransferHash() => r'433f4da669925200b708548762ed79ae9c25ed8e';

/// Progress and cancellation remain available after the picker is dismissed.

abstract class _$EmbeddingTransfer extends $Notifier<DownloadProgress?> {
  DownloadProgress? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DownloadProgress?, DownloadProgress?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DownloadProgress?, DownloadProgress?>,
              DownloadProgress?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
