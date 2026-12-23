import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_mobile/app/picker/asset_picker.dart';
import 'package:mui/mui.dart';

class MobileFilePicker extends NativeFileDialogs {
  @override
  bool get canTakePhoto => true;

  @override
  Future<List<XFile>> pickImages(BuildContext context, {int maxAssets = 9}) {
    return MAssetPicker.pickImages(context, maxAssets: maxAssets);
  }

  @override
  Future<XFile?> pickVideo(BuildContext context) {
    return MAssetPicker.pickVideo(context);
  }

  @override
  Future<XFile?> takePhoto() => MAssetPicker.takePhoto();
}
