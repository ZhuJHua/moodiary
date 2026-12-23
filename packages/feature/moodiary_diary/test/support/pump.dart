import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

Future<void> pumpTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Widget muiTestApp(
  Widget child, {
  List<Override> overrides = const [],
  Locale locale = const Locale('zh'),
  MuiDensity density = const MuiDensity.touch(),
  Brightness brightness = Brightness.light,
  bool wrapScaffold = true,
  MSidePanel? startPanel,
  Key? scaffoldKey,
  TransitionBuilder? builder,
}) {
  final navigatorKey = GlobalKey<NavigatorState>();
  return ProviderScope(
    retry: (_, _) => null,
    overrides: overrides,
    child: TranslationProvider(
      child: MuiTestApp(
        locale: locale,
        density: density,
        brightness: brightness,
        navigatorKey: navigatorKey,
        builder: (context, child) {
          final host = MToastHost(navigatorKey: navigatorKey, child: child!);
          return builder?.call(context, host) ?? host;
        },
        home: wrapScaffold
            ? MScaffold(key: scaffoldKey, startPanel: startPanel, body: child)
            : child,
      ),
    ),
  );
}

class EmptyTombstones extends Fake implements TombstoneRepository {
  @override
  Future<SyncTombstone?> getByKey(String key) async => null;
}
