import 'package:mui/mui.dart';
import 'package:mui/src/components/primitives/shape.dart'
    show MSliverClipRSuperellipse;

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
    final radius = BorderRadius.circular(theme.containerRadius(.group));
    return SliverMainAxisGroup(
      slivers: [
        if (title case final label?)
          SliverToBoxAdapter(child: MListHeader(title: label)),
        MuiRadiusScope(
          radius: radius,
          child: MSliverClipRSuperellipse(
            borderRadius: radius,
            clipOverlap: ClipOverlapBehavior.none,
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                color: color ?? theme.colors.fillSubtle,
              ),
              sliver: SliverList.separated(
                itemCount: children.length,
                itemBuilder: (_, index) => children[index],
                separatorBuilder: (_, _) => const MListDivider(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The box form of [MSliverSettingGroup] for short lists inside sheets and
/// forms. Rows share a rounded fill over the panel, with inset dividers.
class MListGroup extends StatelessWidget {
  final List<Widget> children;
  final Color? color;

  const MListGroup({super.key, required this.children, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final radius = BorderRadius.circular(theme.containerRadius(.group));
    return MuiRadiusScope(
      radius: radius,
      child: MClip(
        borderRadius: radius,
        child: ColoredBox(
          color: color ?? theme.colors.fill,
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
      ),
    );
  }
}
