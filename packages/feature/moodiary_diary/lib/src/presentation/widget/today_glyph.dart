import 'package:moodiary_components/moodiary_components.dart';

// Lucide has no dated calendar icons.
class TodayGlyph extends StatelessWidget {
  final int day;

  const TodayGlyph({super.key, required this.day});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 24,
      child: Stack(
        children: [
          const Center(child: Icon(LucideIcons.calendar, size: 24)),
          Positioned.fill(
            top: 7,
            child: Center(
              child: Text(
                '$day',
                maxLines: 1,
                style: context.theme.typography.labelSmall.emphasized.text
                    .copyWith(fontSize: 9, height: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
