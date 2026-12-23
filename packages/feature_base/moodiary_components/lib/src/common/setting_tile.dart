import 'package:mui/mui.dart';

class SettingInputTile extends StatelessWidget {
  const SettingInputTile({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    this.leading,
    this.onValue,
    this.hintText,
    this.helperText,
    this.allowEmpty = false,
    this.obscureText = false,
  });

  final String title;

  final String? subtitle;

  final String value;

  final Widget? leading;

  final void Function(String value)? onValue;

  final String? hintText;
  final String? helperText;

  /// Deliver an empty submission to [onValue] so a saved key can be removed.
  final bool allowEmpty;

  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final hasValue = value.trim().isNotEmpty;
    return MListTile(
      title: title,
      leading: leading,
      subtitle:
          subtitle ??
          (hasValue
              ? context.muiL10n.configured
              : context.muiL10n.notConfigured),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => _showInputDialog(context),
    );
  }

  Future<void> _showInputDialog(BuildContext context) async {
    final result = await MAlert.prompt(
      context,
      title: title,
      initialValue: value,
      hintText: hintText,
      helperText: helperText,
      showClear: allowEmpty || !obscureText,
      showCloseButton: context.theme.density.mode == .pointer,
      obscureText: obscureText,
      confirmLabel: context.muiL10n.save,
    );
    if (result != null && (allowEmpty || result.isNotEmpty)) {
      onValue?.call(result);
    }
  }
}
