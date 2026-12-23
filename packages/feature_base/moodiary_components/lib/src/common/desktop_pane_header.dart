import 'package:mui/mui.dart';

class DesktopPaneHeader extends StatelessWidget {
  const DesktopPaneHeader({
    super.key,
    required this.title,
    this.secondary,
    this.leading = const [],
    this.actions = const [],
  });

  static const height = 48.0;

  final String title;
  final String? secondary;
  final List<Widget> leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 4,
        children: [
          ...leading,
          Expanded(
            child: Text.rich(
              TextSpan(
                text: title,
                children: [
                  if (secondary case final text?)
                    TextSpan(
                      text: '  $text',
                      style: type.bodySmall.textMuted.tabular,
                    ),
                ],
              ),
              style: type.titleMedium.emphasized.text,
              maxLines: 1,
              overflow: .ellipsis,
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
