import 'package:mui/mui.dart';

class SettingChoiceSheet<T> extends StatefulWidget {
  const SettingChoiceSheet({
    super.key,
    required this.title,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  final String title;
  final T selected;
  final List<MSheetOption<T>> options;
  final Future<void> Function(T) onSelected;

  @override
  State<SettingChoiceSheet<T>> createState() => _SettingChoiceSheetState<T>();
}

class _SettingChoiceSheetState<T> extends State<SettingChoiceSheet<T>> {
  bool _applying = false;

  Future<void> _select(T value) async {
    final route = ModalRoute.of(context)!;
    if (_applying || !route.isCurrent) return;
    setState(() => _applying = true);
    try {
      await widget.onSelected(value);
    } catch (_) {
      if (mounted) setState(() => _applying = false);
      rethrow;
    }
    if (route.isCurrent) {
      route.navigator!.pop();
    } else if (route.isActive) {
      route.navigator!.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) => MSheetScaffold<void>(
    title: widget.title,
    actions: [MAction(label: context.muiL10n.cancel)],
    child: Column(
      mainAxisSize: .min,
      children: [for (final option in widget.options) _option(option)],
    ),
  );

  Widget _option(MSheetOption<T> option) {
    final selected = option.value == widget.selected;
    final onTap = _applying ? null : () => _select(option.value);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: option.label,
      enabled: !_applying,
      checked: selected,
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: MSheetOptionTile<T>(
        option: option,
        selected: selected,
        onTap: onTap,
      ),
    );
  }
}
