// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'file_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(filePicker)
final filePickerProvider = FilePickerProvider._();

final class FilePickerProvider
    extends $FunctionalProvider<IFilePicker, IFilePicker, IFilePicker>
    with $Provider<IFilePicker> {
  FilePickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'filePickerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$filePickerHash();

  @$internal
  @override
  $ProviderElement<IFilePicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IFilePicker create(Ref ref) {
    return filePicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IFilePicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IFilePicker>(value),
    );
  }
}

String _$filePickerHash() => r'7690b6847c798d3e03c03e32ea08b40f021c8bc9';

@ProviderFor(heifDecoder)
final heifDecoderProvider = HeifDecoderProvider._();

final class HeifDecoderProvider
    extends $FunctionalProvider<IHeifDecoder, IHeifDecoder, IHeifDecoder>
    with $Provider<IHeifDecoder> {
  HeifDecoderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'heifDecoderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$heifDecoderHash();

  @$internal
  @override
  $ProviderElement<IHeifDecoder> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  IHeifDecoder create(Ref ref) {
    return heifDecoder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(IHeifDecoder value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<IHeifDecoder>(value),
    );
  }
}

String _$heifDecoderHash() => r'02b16d30160ad83b805086bf167d4629e2427152';

@ProviderFor(photoLibrary)
final photoLibraryProvider = PhotoLibraryProvider._();

final class PhotoLibraryProvider
    extends $FunctionalProvider<PhotoLibrary?, PhotoLibrary?, PhotoLibrary?>
    with $Provider<PhotoLibrary?> {
  PhotoLibraryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoLibraryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoLibraryHash();

  @$internal
  @override
  $ProviderElement<PhotoLibrary?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoLibrary? create(Ref ref) {
    return photoLibrary(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoLibrary? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoLibrary?>(value),
    );
  }
}

String _$photoLibraryHash() => r'869822e03581dfb44b83bdd628643a6942335009';

@ProviderFor(photoCamera)
final photoCameraProvider = PhotoCameraProvider._();

final class PhotoCameraProvider
    extends $FunctionalProvider<PhotoCamera?, PhotoCamera?, PhotoCamera?>
    with $Provider<PhotoCamera?> {
  PhotoCameraProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'photoCameraProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$photoCameraHash();

  @$internal
  @override
  $ProviderElement<PhotoCamera?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PhotoCamera? create(Ref ref) {
    return photoCamera(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PhotoCamera? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PhotoCamera?>(value),
    );
  }
}

String _$photoCameraHash() => r'3b7c22f601cc55c57dd230ca7f0ca78a9666f18a';
