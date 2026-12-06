import 'package:mui/mui.dart';

class ContentDefaults extends StatelessWidget {
  const ContentDefaults({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return DefaultTextStyle(
      style: theme.typography.bodyMedium.onSurface,
      child: IconTheme.merge(
        data: IconThemeData(color: theme.colors.onSurface),
        child: child,
      ),
    );
  }
}
