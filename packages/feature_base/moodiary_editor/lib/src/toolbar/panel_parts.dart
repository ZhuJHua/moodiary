import 'package:mui/mui.dart';

import 'editor_command.dart';

typedef EditorExec = void Function(
  EditorCommand command, [
  Map<String, Object?>? args,
]);

Color panelSelectedColor(BuildContext context) =>
    MSegment.selectedColor(context);

Color panelSelectedForeground(BuildContext context) =>
    MSegment.selectedForeground(context);
