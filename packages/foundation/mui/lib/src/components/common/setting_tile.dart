import 'package:mui/mui.dart';

class SettingTitleTile extends MListHeader {
  const SettingTitleTile({super.key, required super.title, super.subtitle});
}

class MSettingDivider extends MListDivider {
  const MSettingDivider({super.key});
}

class SettingListTile extends StatelessWidget {
  const SettingListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.leading,
    this.isFirst,
    this.isLast,
    this.contentPadding,
    this.tileColor,
    this.shape,
    this.selected = false,
    this.canRequestFocus = true,
  });

  final dynamic title;

  final dynamic subtitle;

  final Widget? trailing;

  final Widget? leading;

  final VoidCallback? onTap;

  final bool? isFirst;

  final bool? isLast;

  final EdgeInsets? contentPadding;

  final Color? tileColor;

  final ShapeBorder? shape;

  final bool selected;

  final bool canRequestFocus;

  @override
  Widget build(BuildContext context) {
    return MListTile(
      title: title is String ? title as String : '',
      titleWidget: title is Widget ? title as Widget : null,
      subtitle: subtitle,
      leading: leading,
      trailing: trailing,
      onTap: onTap,
      isFirst: isFirst,
      isLast: isLast,
      contentPadding: contentPadding,
      tileColor: tileColor,
      shape: shape,
      selected: selected,
      canRequestFocus: canRequestFocus,
    );
  }
}

class SettingSwitchListTile extends StatelessWidget {
  const SettingSwitchListTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.isFirst,
    this.isLast,
    this.secondary,
    this.isSingle,
  });

  final dynamic title;

  final dynamic subtitle;

  final bool value;

  final ValueChanged<bool>? onChanged;

  final Widget? secondary;

  final bool? isFirst;

  final bool? isLast;

  final bool? isSingle;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return SettingListTile(
      title: title,
      subtitle: subtitle,
      leading: secondary,
      isFirst: isSingle == true ? true : isFirst,
      isLast: isSingle == true ? true : isLast,
      trailing: Switch(value: value, onChanged: onChanged),
      canRequestFocus: false,
      onTap: onChanged == null ? null : () => onChanged(!value),
    );
  }
}

class SettingCheckboxListTile extends StatelessWidget {
  const SettingCheckboxListTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.isFirst,
    this.isLast,
    this.secondary,
    this.isSingle,
  });

  final dynamic title;

  final dynamic subtitle;

  final bool value;

  final ValueChanged<bool>? onChanged;

  final Widget? secondary;

  final bool? isFirst;

  final bool? isLast;

  final bool? isSingle;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: Semantics(
        checked: value,
        enabled: onChanged != null,
        child: SettingListTile(
          title: title,
          subtitle: subtitle,
          leading: secondary,
          isFirst: isSingle == true ? true : isFirst,
          isLast: isSingle == true ? true : isLast,
          trailing: ExcludeSemantics(
            child: SizedBox.square(
              dimension: 22,
              child: MSelectMark(selected: value, enabled: onChanged != null),
            ),
          ),
          onTap: onChanged == null ? null : () => onChanged(!value),
        ),
      ),
    );
  }
}

class SettingInputTile extends StatelessWidget {
  const SettingInputTile({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    this.leading,
    this.onValue,
    this.isFirst = false,
    this.isLast = false,
    this.hintText,
    this.obscureText = false,
  });

  final String title;

  final String? subtitle;

  final String value;

  final Widget? leading;

  final bool isFirst;

  final bool isLast;

  final void Function(String value)? onValue;

  final String? hintText;

  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final hasValue = value.trim().isNotEmpty;
    return SettingListTile(
      isFirst: isFirst,
      isLast: isLast,
      title: title,
      leading: leading,
      subtitle:
          subtitle ??
          (hasValue
              ? context.muiL10n.configured
              : context.muiL10n.notConfigured),
      trailing: IconButton.filled(
        tooltip: context.muiL10n.input,
        icon: Icon(LucideIcons.squarePen, color: scheme.onPrimary),
        onPressed: () => _showInputDialog(context),
      ),
    );
  }

  Future<void> _showInputDialog(BuildContext context) async {
    final result = await MAlert.prompt(
      context,
      title: title,
      initialValue: value,
      hintText: hintText,
      obscureText: obscureText,
      confirmLabel: context.muiL10n.save,
    );
    if (result != null && result.isNotEmpty) onValue?.call(result);
  }
}
