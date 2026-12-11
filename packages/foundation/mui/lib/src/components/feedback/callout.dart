import 'package:mui/mui.dart';

enum MCalloutLevel { info, success, warning, error }

class MCallout extends StatelessWidget {
  const MCallout({
    super.key,
    required this.message,
    this.level = .info,
    this.title,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  }) : assert((actionLabel == null) == (onAction == null));

  final String message;
  final MCalloutLevel level;
  final String? title;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final status = switch (level) {
      .info => colors.info,
      .success => colors.success,
      .warning => colors.warning,
      .error => colors.danger,
    };
    final typography = theme.typography;
    final body = Text(
      message,
      style: typography.bodyMedium.withColor(status.onSubtle),
    );
    Widget content = Row(
      crossAxisAlignment: .start,
      spacing: 12,
      children: [
        Padding(
          padding: const .only(top: 1),
          child: Icon(
            icon ??
                switch (level) {
                  .info => LucideIcons.info,
                  .success => LucideIcons.circleCheck,
                  .warning => LucideIcons.triangleAlert,
                  .error => LucideIcons.circleAlert,
                },
            size: 20,
            color: status.onSubtle,
          ),
        ),
        Expanded(
          child: title == null
              ? body
              : Column(
                  crossAxisAlignment: .start,
                  spacing: 2,
                  children: [
                    Text(
                      title!,
                      style: typography.titleSmall.emphasized.withColor(
                        status.onSubtle,
                      ),
                    ),
                    body,
                  ],
                ),
        ),
      ],
    );
    if (onAction != null) {
      content = Row(
        spacing: 12,
        children: [
          Expanded(child: content),
          MButton(
            variant: .plain,
            size: .sm,
            foregroundColor: status.onSubtle,
            onPressed: onAction,
            label: actionLabel!,
          ),
        ],
      );
    }
    if (onDismiss != null) {
      content = Row(
        crossAxisAlignment: .start,
        spacing: 4,
        children: [
          Expanded(child: content),
          Transform.translate(
            offset: Offset(
              0,
              theme.density.mode == MuiDensityMode.touch
                  ? -6
                  : onAction == null
                  ? -4
                  : 0,
            ),
            child: MIconButton(
              tooltip: context.muiL10n.close,
              size: .sm,
              foregroundColor: status.onSubtle,
              onPressed: onDismiss,
              icon: const Icon(LucideIcons.x, size: 18),
            ),
          ),
        ],
      );
    }
    final radius = theme.containerBorderRadius(.group);
    return DecoratedBox(
      decoration: MuiShape.decoration(
        color: status.subtle,
        borderRadius: radius,
      ),
      child: MuiRadiusScope(
        radius: radius,
        child: Padding(
          padding: .fromLTRB(16, 12, onDismiss == null ? 16 : 8, 12),
          child: content,
        ),
      ),
    );
  }
}
