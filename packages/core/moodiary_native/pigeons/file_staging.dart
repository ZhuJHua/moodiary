import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/file_staging.g.dart',
    dartPackageName: 'moodiary_native',
    swiftOut:
        'darwin/moodiary_native/Sources/moodiary_native/FileStaging.g.swift',
    swiftOptions: SwiftOptions(includeErrorClass: false),
  ),
)
@HostApi()
abstract class FileStagingApi {
  int prepareDownloadDirectory(String path);

  String replacementDirectory(String destination);

  /// Returns 'exists' on a name collision and null on success.
  String? publishExport(String staged, String destination);
  @async
  String? showSavePanel(String suggestedName);
}
