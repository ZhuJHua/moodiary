import 'package:mui/mui.dart';

/// The shell reserves the last 32 px of the header for its close button.
class DesktopSettingsPage extends StatelessWidget {
  const DesktopSettingsPage({
    super.key,
    required this.title,
    required this.slivers,
    this.parents = const [],
    this.action,
    this.footer,
  });
  final String title;
  final List<String> parents;
  final Widget? action;
  final Widget? footer;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final colors = context.theme.colors;
    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 12, 64, 12),
              child: Row(
                spacing: 8,
                children: [
                  for (final (index, label) in parents.indexed) ...[
                    Flexible(
                      child: MInkWell(
                        onTap: () {
                          final navigator = Navigator.of(context);
                          for (
                            var i = index;
                            i < parents.length && navigator.canPop();
                            i++
                          ) {
                            navigator.pop();
                          }
                        },
                        borderRadius: BorderRadius.circular(
                          MuiRadius.forHeight(32),
                        ),
                        child: SizedBox(
                          height: 32,
                          child: Row(
                            mainAxisSize: .min,
                            spacing: 4,
                            children: [
                              if (index == 0)
                                Icon(
                                  LucideIcons.chevronLeft,
                                  size: 16,
                                  color: colors.textMuted,
                                ),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: .ellipsis,
                                  style: type.bodyMedium.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Text('/', style: type.bodyMedium.withColor(colors.border)),
                  ],
                  Expanded(
                    flex: 2,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: parents.isEmpty
                          ? type.titlePage.emphasized.text
                          : type.bodyMedium.emphasized.text,
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                  sliver: SliverMainAxisGroup(slivers: slivers),
                ),
              ],
            ),
          ),
          if (footer != null) ...[const MDivider(), footer!],
        ],
      ),
    );
  }
}
