import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
// Override 未从 flutter_riverpod 导出（3.4.2 show 名单未带），需从 riverpod_annotation 导入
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
