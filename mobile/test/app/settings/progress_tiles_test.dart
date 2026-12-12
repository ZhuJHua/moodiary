import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/image_optimize_tile.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/stress_test_tile.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

class _Decoder extends Fake implements IHeifDecoder {}

class _Diaries extends Fake implements DiaryRepository {
  final scan = Completer<List<Diary>>();
  final images = Completer<ReferencedMedia>();
  var scans = 0;
  final batches = <List<String>>[];
  final gates = [Completer<void>(), Completer<void>()];

  @override
  Future<List<Diary>> getDiariesReferencingMedia({
    required MediaType kind,
    required List<String> suffixes,
  }) => scan.future;

  @override
  Future<ReferencedMedia> collectReferencedMedia() async {
    if (scans++ == 0) {
      return (
        images: {'first', 'second'},
        audios: <String>{},
        videos: <String>{},
        files: <String>{},
      );
    }
    return images.future;
  }

  @override
  Future<List<Diary>> getAllDiaries() async {
    final diary = Diary.empty(type: .markdown);
    return [
      diary,
      for (var index = 0; index < 1000; index++)
        diary.copyWith(id: 'stress-1-$index'),
    ];
  }

  @override
  Future<void> deleteDiariesByIds(List<String> ids) {
    batches.add(ids);
    return gates[batches.length - 1].future;
  }

  @override
  Future<void> insertDiaries(
    List<Diary> incoming, {
    bool fromSync = false,
    IndexMode index = .inline,
  }) {
    batches.add(incoming.map((diary) => diary.id).toList());
    return gates[batches.length - 1].future;
  }
}

Future<NavigatorState> _pumpTile(
  WidgetTester tester,
  _Diaries repo,
  Widget tile,
) async {
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        diaryRepositoryProvider.overrideWithValue(repo),
        heifDecoderProvider.overrideWithValue(_Decoder()),
      ],
      child: TranslationProvider(
        child: MuiTestApp(
          navigatorKey: key,
          builder: (_, child) => MToastHost(navigatorKey: key, child: child!),
          home: MScaffold(body: tile),
        ),
      ),
    ),
  );
  return key.currentState!;
}

Future<void> _tapAction(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final fail in [false, true]) {
    testWidgets(
      'image optimization displays counts and cleans up, failure=$fail',
      (tester) async {
        final repo = _Diaries();
        final navigator = await _pumpTile(
          tester,
          repo,
          const ImageOptimizeTile(),
        );
        await _tapAction(tester, l10n.app.imageOptimizeTitle);
        await _tapAction(tester, l10n.app.imageOptimizeStart);
        expect(
          tester.widget<MProgressBar>(find.byType(MProgressBar)).value,
          isNull,
        );
        await tester.binding.handlePopRoute();
        repo.scan.complete([]);
        await tester.pump();
        expect(find.text('0 / 2'), findsOneWidget);
        if (fail) {
          final cover = MPageRoute<void>(builder: (_) => const Text('cover'));
          unawaited(navigator.push(cover));
          await tester.pump();
          repo.images.completeError(StateError('scan failed'));
          await tester.pump();
          expect(cover.isCurrent, isTrue);
          navigator.pop();
        } else {
          repo.images.complete((
            images: <String>{},
            audios: <String>{},
            videos: <String>{},
            files: <String>{},
          ));
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text(l10n.app.imageOptimizeRunning), findsNothing);
        if (fail) {
          expect(find.text(l10n.app.imageOptimizeFailed), findsOneWidget);
        } else {
          expect(find.text(l10n.app.imageOptimizeDoneTitle), findsOneWidget);
          expect(
            find.textContaining(l10n.app.imageOptimizeScanned(count: 0)),
            findsOneWidget,
          );
          await _tapAction(tester, l10n.app.imageOptimizeOk);
        }
        expect(
          tester.widget<MListTile>(find.byType(MListTile)).onTap,
          isNotNull,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final clear in [false, true]) {
    for (final fail in [false, true]) {
      testWidgets(
        'stress ${clear ? "cleanup" : "generation"} reports batch progress, failure=$fail',
        (tester) async {
          final repo = _Diaries();
          await _pumpTile(tester, repo, const StressTestTile());
          await _tapAction(tester, l10n.app.stressTitle);
          await _tapAction(
            tester,
            clear ? l10n.app.stressClear : l10n.app.stressGenerate,
          );
          if (!clear) {
            await tester.enterText(find.byType(EditableText), '1000');
            await _tapAction(tester, l10n.app.stressGenerate);
          }
          expect(find.text('0%  (0/1000)'), findsOneWidget);
          await tester.tapAt(const Offset(1, 1));
          await tester.binding.handlePopRoute();
          repo.gates.first.complete();
          await tester.pump();
          await tester.pump(Duration.zero);
          expect(find.text('50%  (500/1000)'), findsOneWidget);
          expect(
            tester.widget<MProgressBar>(find.byType(MProgressBar)).value,
            .5,
          );
          expect(repo.batches.map((batch) => batch.length), [500, 500]);
          if (fail) {
            repo.gates.last.completeError(StateError('batch failed'));
          } else {
            repo.gates.last.complete();
          }
          await tester.pump();
          await tester.pump(Duration.zero);
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.byType(MProgressBar), findsNothing);
          final message = switch ((clear, fail)) {
            (true, true) => l10n.app.stressClearFailed,
            (false, true) => l10n.app.stressGenerateFailed,
            (true, false) => l10n.app.stressCleared(count: 1000),
            (false, false) => l10n.app.stressGenerated(count: 1000),
          };
          expect(find.text(message), findsOneWidget);
          expect(
            tester.widget<MListTile>(find.byType(MListTile)).onTap,
            isNotNull,
          );
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
