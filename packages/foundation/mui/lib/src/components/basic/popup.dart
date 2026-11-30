import 'package:mui/mui.dart';

void showPopupWidget({
  required BuildContext targetContext,
  required Widget child,
}) {
  MPopover.show<void>(
    targetContext,
    anchor: targetContext,
    builder: (_) => Padding(padding: const EdgeInsets.all(6), child: child),
  );
}
