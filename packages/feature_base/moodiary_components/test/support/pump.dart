import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
// flutter_riverpod does not export Override.
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

Widget muiTestApp(
  Widget child, {
  List<Override> overrides = const [],
  Locale locale = const Locale('zh'),
  bool wrapScaffold = true,
}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: overrides,
    child: TranslationProvider(
      child: MuiTestApp(
        locale: locale,
        home: wrapScaffold
            ? MScaffold(
                body: Align(alignment: Alignment.topLeft, child: child),
              )
            : child,
      ),
    ),
  );
}
