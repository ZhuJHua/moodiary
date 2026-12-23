// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'markdown_import_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(markdownImporter)
final markdownImporterProvider = MarkdownImporterProvider._();

final class MarkdownImporterProvider
    extends
        $FunctionalProvider<
          MarkdownImporter,
          MarkdownImporter,
          MarkdownImporter
        >
    with $Provider<MarkdownImporter> {
  MarkdownImporterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'markdownImporterProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$markdownImporterHash();

  @$internal
  @override
  $ProviderElement<MarkdownImporter> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MarkdownImporter create(Ref ref) {
    return markdownImporter(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MarkdownImporter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MarkdownImporter>(value),
    );
  }
}

String _$markdownImporterHash() => r'8c151522a8b56d179430c774f720d5002ccd4fb5';
