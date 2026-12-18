import 'package:mui/mui.dart';

class DesktopExportFooter extends StatelessWidget {
  const DesktopExportFooter({super.key, this.summary, required this.actions});
  final Widget? summary;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
    child: Row(
      spacing: 12,
      children: [
        Expanded(child: summary ?? const SizedBox.shrink()),
        ...actions,
      ],
    ),
  );
}
