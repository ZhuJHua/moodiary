import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'image_export_controller.dart';

Widget imageExportPreview(
  BuildContext context,
  ImageExportController controller,
) {
  final l10n = context.l10n;
  final scheme = context.theme.colors;
  if (controller.error != null) {
    return Center(
      child: Padding(
        padding: const .all(24),
        child: Text(
          controller.error is EmptyImageScope
              ? l10n.share.empty
              : l10n.share.renderFailed(error: '${controller.error}'),
          textAlign: .center,
          style: context.theme.typography.bodyMedium.textMuted,
        ),
      ),
    );
  }
  if (controller.bands.isEmpty) {
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          const MSpinner(size: MSpinner.lg),
          const SizedBox(height: 16),
          Text(
            l10n.share.rendering,
            style: context.theme.typography.bodyMedium.textMuted,
          ),
        ],
      ),
    );
  }

  return ColoredBox(
    color: scheme.fillSubtle,
    child: LayoutBuilder(
      builder: (context, constraints) {
        const padding = EdgeInsets.fromLTRB(24, 20, 24, 24);
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - padding.vertical,
            ),
            child: Center(
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  borderRadius: .circular(context.theme.radii.sm),
                  shadows: [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: MClip.circular(
                  radius: context.theme.radii.sm,
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      for (final band in controller.bands)
                        RawImage(
                          image: band,
                          width: controller.settings.image.widthDp,
                          fit: .fitWidth,
                          filterQuality: .medium,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
