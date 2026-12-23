import 'package:moodiary_files/moodiary_files.dart';

String storageSize(num bytes) {
  final value = AppFiles.bytesToUnits(bytes.round());
  return '${value['size']} ${value['unit']}';
}
