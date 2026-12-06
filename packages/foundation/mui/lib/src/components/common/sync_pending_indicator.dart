import 'package:mui/mui.dart';

class SyncPendingSummaryCard extends StatelessWidget {
  final int newCount;

  final int updateCount;

  final String Function(int newCount, int updateCount) label;

  const SyncPendingSummaryCard({
    super.key,
    required this.newCount,
    required this.updateCount,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return MSurface(
      color: scheme.surfaceContainerLow,
      radius: MuiRadius.md.topLeft.x,
      child: Padding(
        padding: const .symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const MSpinner(size: MSpinner.sm),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label(newCount, updateCount),
                style: context.theme.typography.bodyMedium.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
