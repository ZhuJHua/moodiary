// wechat_assets_picker 10.1.3 reads the legacy SDK strings.
// ignore_for_file: deprecated_member_use
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalMaterialLocalizations;
import 'package:mui/mui.dart';

/// Keeps the pages wechat_assets_picker draws itself on one theme and supplies
/// the strings they read.
class PickerScope extends StatelessWidget {
  const PickerScope({super.key, required this.theme, required this.child});

  final MuiThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) => MuiTheme(
    data: theme,
    child: Localizations.override(
      context: context,
      delegates: const [GlobalMaterialLocalizations.delegate],
      child: child,
    ),
  );
}
