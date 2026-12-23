import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class DesktopCategoryMark extends StatelessWidget {
  const DesktopCategoryMark(this.category, {super.key, this.size = 8});
  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: categoryColorOf(id: category.id, colorValue: category.color),
      borderRadius: BorderRadius.circular(2),
    ),
  );
}
