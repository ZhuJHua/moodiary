import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_mobile/app/di/app_startup.dart';
import 'package:moodiary_mobile/main.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

void main() {
  for (final failed in [true, false]) {
    testWidgets(
      'hidden startup releases without a scheduled rebuild (failed: $failed)',
      (tester) async {
        final startup = Completer<void>();
        var releases = 0;
        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              appStartupProvider.overrideWith((ref) => startup.future),
            ],
            child: AppStartupWidget(onFirstFrameReady: () => releases++),
          ),
        );
        final binding = tester.binding;
        addTearDown(
          () =>
              binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
        );
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        expect(binding.framesEnabled, isFalse);
        if (failed) {
          startup.completeError(StateError('hidden'));
        } else {
          startup.complete();
        }
        await tester.idle();
        expect(releases, 1);
        expect(find.byType(BootFailurePage), findsNothing);
        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        if (failed) {
          await tester.pumpAndSettle();
          expect(find.byType(BootFailurePage), findsOneWidget);
        } else {
          // The real success tree needs the storage and database bootstraps.
          await tester.pumpWidget(const SizedBox.shrink());
        }
        expect(releases, 1);
      },
    );
  }

  testWidgets(
    'AppStartupWidget holds first frame while loading and releases once on error',
    (tester) async {
      final startup = Completer<void>();
      var releases = 0;

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [appStartupProvider.overrideWith((ref) => startup.future)],
          child: AppStartupWidget(onFirstFrameReady: () => releases++),
        ),
      );

      expect(releases, 0);
      expect(find.byType(BootFailurePage), findsNothing);

      startup.completeError(StateError('boom'));
      await tester.pumpAndSettle();

      expect(releases, 1);
      expect(find.byType(BootFailurePage), findsOneWidget);
    },
  );

  testWidgets(
    'AppStartupWidget releases first frame once even when startup is already settled',
    (tester) async {
      var releases = 0;

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            appStartupProvider.overrideWith(
              (ref) => Future<void>.error(StateError('immediate')),
            ),
          ],
          child: AppStartupWidget(onFirstFrameReady: () => releases++),
        ),
      );
      await tester.pumpAndSettle();

      expect(releases, 1);
      expect(find.byType(BootFailurePage), findsOneWidget);
    },
  );
}
