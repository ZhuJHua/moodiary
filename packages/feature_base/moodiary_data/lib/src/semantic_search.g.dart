// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'semantic_search.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(semanticSearch)
final semanticSearchProvider = SemanticSearchProvider._();

final class SemanticSearchProvider
    extends
        $FunctionalProvider<SemanticSearch?, SemanticSearch?, SemanticSearch?>
    with $Provider<SemanticSearch?> {
  SemanticSearchProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'semanticSearchProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$semanticSearchHash();

  @$internal
  @override
  $ProviderElement<SemanticSearch?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SemanticSearch? create(Ref ref) {
    return semanticSearch(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SemanticSearch? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SemanticSearch?>(value),
    );
  }
}

String _$semanticSearchHash() => r'0fc80f28f9fd6321a5f0b7625b7c64a2a095904f';
