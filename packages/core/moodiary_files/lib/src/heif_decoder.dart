import 'dart:io';

import 'package:platform_image_converter/platform_image_converter.dart';

abstract class IHeifDecoder {
  Future<String?> convert(String srcPath, {required String outputPath});
}

class PlatformHeifDecoder implements IHeifDecoder {
  PlatformHeifDecoder({this.onFailure});

  final void Function()? onFailure;

  @override
  Future<String?> convert(String srcPath, {required String outputPath}) async {
    try {
      final jpeg = await ImageConverter.convert(
        inputData: await File(srcPath).readAsBytes(),
        quality: 90,
      );
      if (jpeg.isEmpty) throw const FormatException('Empty JPEG');
      await File(outputPath).writeAsBytes(jpeg);
      return outputPath;
    } catch (_) {
      onFailure?.call();
      rethrow;
    }
  }
}
