import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class MoodDeltaPill extends StatelessWidget {
  final double delta;
  const MoodDeltaPill({super.key, required this.delta});

  @override
  Widget build(BuildContext context) => MTag(
    label: context.l10n.insights.signedDelta(
      sign: delta < 0 ? '−' : '+',
      value: delta.abs().toStringAsFixed(1),
    ),
    icon: delta < 0 ? LucideIcons.trendingDown : LucideIcons.trendingUp,
    tone: .selected,
  );
}
