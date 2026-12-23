import 'package:moodiary_storage/moodiary_storage.dart';

abstract final class HfHub {
  static const officialEndpoint = 'https://huggingface.co';

  /// The download base URL for a stored endpoint; blank is the official site.
  static String normalize(String endpoint) {
    var base = endpoint.trim();
    if (base.isEmpty) return officialEndpoint;
    if (!base.contains('://')) base = 'https://$base';
    return base.replaceFirst(RegExp(r'/+$'), '');
  }

  static String resolve(String hfPath) =>
      '${normalize(MoodiaryKVs.modelDownloadEndpoint.get() ?? '')}/$hfPath';
}
