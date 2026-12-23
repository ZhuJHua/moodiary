import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

class RouteErrorPage extends StatelessWidget {
  final Uri uri;
  final Exception? error;

  const RouteErrorPage({super.key, required this.uri, this.error});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final l10n = context.l10n;
    return MScaffold(
      appBar: const MAppBar(),
      body: Center(
        child: Padding(
          padding: const .symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon(
                LucideIcons.compass,
                size: 48,
                color: theme.colors.textMuted,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.app.routeErrorTitle,
                style: theme.typography.titleMedium.emphasized.text,
              ),
              const SizedBox(height: 8),
              Text(
                uri.toString(),
                textAlign: .center,
                style: theme.typography.bodySmall.textMuted,
              ),
              if (kDebugMode && error != null) ...[
                const SizedBox(height: 8),
                Text(
                  '$error',
                  textAlign: .center,
                  style: theme.typography.bodySmall.dangerText,
                ),
              ],
              const SizedBox(height: 24),
              MButton(
                label: l10n.app.routeErrorBackHome,
                onPressed: () => const DiaryHomeRoute().go(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
