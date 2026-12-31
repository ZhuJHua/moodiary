// wechat_assets_picker reads the SDK's Material strings.
// ignore_for_file: deprecated_member_use
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalMaterialLocalizations;
import 'package:moodiary_mobile/app/picker/i18n/localizations.dart';
import 'package:mui/mui.dart';

/// Themes the pages wechat_assets_picker draws and supplies their strings.
class PickerScope extends StatelessWidget {
  const PickerScope({super.key, required this.theme, required this.child});

  final MuiThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) => MuiTheme(
    data: theme,
    child: Localizations.override(
      context: context,
      delegates: const [
        GlobalPickerLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
      ],
      child: child,
    ),
  );
}
