// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tag_catalog.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(tagsById)
final tagsByIdProvider = TagsByIdProvider._();

final class TagsByIdProvider
    extends
        $FunctionalProvider<
          AsyncValue<Map<String, Tag>>,
          Map<String, Tag>,
          FutureOr<Map<String, Tag>>
        >
    with $FutureModifier<Map<String, Tag>>, $FutureProvider<Map<String, Tag>> {
  TagsByIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tagsByIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tagsByIdHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, Tag>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, Tag>> create(Ref ref) {
    return tagsById(ref);
  }
}

String _$tagsByIdHash() => r'fb0eccd05b05b47d46d852b06cae0b939e61f200';

@ProviderFor(tagCatalog)
final tagCatalogProvider = TagCatalogProvider._();

final class TagCatalogProvider
    extends
        $FunctionalProvider<
          AsyncValue<({Map<String, Tag> byId, List<TagUsage> usage})>,
          ({Map<String, Tag> byId, List<TagUsage> usage}),
          FutureOr<({Map<String, Tag> byId, List<TagUsage> usage})>
        >
    with
        $FutureModifier<({Map<String, Tag> byId, List<TagUsage> usage})>,
        $FutureProvider<({Map<String, Tag> byId, List<TagUsage> usage})> {
  TagCatalogProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tagCatalogProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tagCatalogHash();

  @$internal
  @override
  $FutureProviderElement<({Map<String, Tag> byId, List<TagUsage> usage})>
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<({Map<String, Tag> byId, List<TagUsage> usage})> create(Ref ref) {
    return tagCatalog(ref);
  }
}

String _$tagCatalogHash() => r'77717a6652fcecd9cee421f222eae11397e0af91';
