import 'package:mui/mui.dart';

class ManagerSearchField extends StatelessWidget {
  const ManagerSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
  });

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .fromLTRB(12, 12, 12, 6),
      child: MField(
        onChanged: onChanged,
        textInputAction: .search,
        hintText: hint,
        leading: const Icon(LucideIcons.search),
      ),
    );
  }
}
