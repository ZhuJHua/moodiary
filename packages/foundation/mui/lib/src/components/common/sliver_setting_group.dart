import 'package:mui/mui.dart';

class MSliverSettingGroup extends StatelessWidget {
  final String? title;

  final List<Widget> children;

  final Color? color;

  const MSliverSettingGroup({
    super.key,
    this.title,
    required this.children,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return SliverMainAxisGroup(
      slivers: [
        if (title case final label?)
          SliverToBoxAdapter(child: MListHeader(title: label)),
        SliverClipRRect(
          borderRadius: BorderRadius.circular(theme.containerRadius(.group)),
          clipOverlap: ClipOverlapBehavior.none,
          sliver: DecoratedSliver(
            decoration: BoxDecoration(color: color ?? theme.colors.fillSubtle),
            sliver: SliverList.separated(
              itemCount: children.length,
              itemBuilder: (_, index) => children[index],
              separatorBuilder: (_, _) => const MListDivider(),
            ),
          ),
        ),
      ],
    );
  }
}

/// The box form of [MSliverSettingGroup] for short lists inside sheets and
/// forms: rows share one rounded fill, separated by inset dividers. It
/// defaults to fillRaised, which matches the page groups in light and stays
/// above a dark sheet, where fillSubtle would sink below it.
class MListGroup extends StatelessWidget {
  final List<Widget> children;
  final Color? color;

  const MListGroup({super.key, required this.children, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(theme.containerRadius(.group)),
      child: ColoredBox(
        color: color ?? theme.colors.fillRaised,
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const MListDivider(),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}
