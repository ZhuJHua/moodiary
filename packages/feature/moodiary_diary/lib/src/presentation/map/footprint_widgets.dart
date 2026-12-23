import 'package:latlong2/latlong.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_models/moodiary_models.dart';

LatLng placeCoordinates(Place p) => LatLng(p.latitude, p.longitude);

class FootprintPin extends StatelessWidget {
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  const FootprintPin({
    super.key,
    required this.count,
    required this.color,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final single = count == 1 && !selected;
    final size = selected ? 38.0 : (single ? 14.0 : (count < 10 ? 26.0 : 30.0));
    return GestureDetector(
      behavior: .opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: context.theme.motion.enter,
          curve: context.theme.motion.emphasized,
          padding: .all(selected ? 7 : 0),
          decoration: BoxDecoration(
            shape: .circle,
            color: color.withValues(alpha: selected ? 0.24 : 0),
          ),
          child: AnimatedContainer(
            duration: context.theme.motion.enter,
            curve: context.theme.motion.emphasized,
            width: size,
            height: size,
            alignment: .center,
            decoration: BoxDecoration(
              color: color,
              shape: .circle,
              border: .all(
                color: theme.colors.onMedia,
                width: selected ? 3 : 2,
              ),
              boxShadow: theme.elevations.high,
            ),
            child: single
                ? null
                : Text(
                    count > 99 ? '99+' : '$count',
                    maxLines: 1,
                    style: theme.typography.labelSmall.emphasized.onMedia
                        .copyWith(fontFeatures: const [.tabularFigures()]),
                  ),
          ),
        ),
      ),
    );
  }
}

class MapCover extends StatelessWidget {
  final String message;
  final List<Widget> actions;

  const MapCover({super.key, required this.message, required this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return ColoredBox(
      color: theme.colors.fillSubtle,
      child: Column(
        mainAxisAlignment: .center,
        children: [
          Icon(LucideIcons.map, size: 32, color: theme.colors.textMuted),
          const SizedBox(height: 12),
          Text(message, style: theme.typography.titleSmall.text),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: .center,
            children: actions,
          ),
        ],
      ),
    );
  }
}
