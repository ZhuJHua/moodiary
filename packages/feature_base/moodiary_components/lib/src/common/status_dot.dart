import 'package:mui/mui.dart';

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 8,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: .circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: color.a * 0.6),
            blurRadius: 8,
          ),
        ],
      ),
    ),
  );
}
