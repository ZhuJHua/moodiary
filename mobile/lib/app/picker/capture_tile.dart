import 'package:moodiary_mobile/app/picker/i18n/localizations.dart';
import 'package:mui/mui.dart';

class CaptureTile extends StatelessWidget {
  const CaptureTile({super.key, required this.video, required this.onTap});

  final bool video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final pickerL10n = context.pickerL10n;
    return MInkWell(
      onTap: onTap,
      child: ColoredBox(
        color: theme.colors.fill,
        child: Column(
          mainAxisAlignment: .center,
          spacing: 6,
          children: [
            Icon(
              video ? LucideIcons.video : LucideIcons.camera,
              size: 22,
              color: theme.colors.textMuted,
            ),
            Text(
              video ? pickerL10n.record : pickerL10n.capture,
              style: theme.typography.labelSmall.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
