import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/home/diary_timeline_tile.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:mui/testing.dart';

final _mui = buildMuiTheme(brightness: Brightness.light);

Diary diary({
  String text = 'body',
  DiaryMood? mood,
  DiaryWeather? weather,
  List<String> audio = const [],
  List<String> video = const [],
}) => Diary(
  id: 'test',
  content: TiptapContent.ensureMedia(
    TiptapContent.wrapPlainText(text),
    images: const [],
    audios: audio,
    videos: video,
  ),
  contentText: text,
  time: DateTime(2026, 7, 20, 9, 15),
  lastModified: DateTime(2026, 7, 20, 9, 15),
  show: true,
  mood: mood,
  weather: weather,
  imageName: const [],
  audioName: audio,
  videoName: video,
  type: DiaryType.tiptap.value,
);

Place place() => Place(
  id: 'p',
  name: '厦门 环岛路',
  latitude: 1,
  longitude: 2,
  lastModified: DateTime(2026),
);

Widget wrap(Widget child) => MuiTestApp(
  theme: _mui,
  home: MScaffold(body: ListView(children: [child])),
);

DiaryTimelineTile tile({
  Diary? d,
  bool dayStart = true,
  bool breakBefore = false,
  Place? place,
  bool selecting = false,
  bool selected = false,
  bool hasAbove = false,
  DiaryMood? moodBelow,
}) {
  final value = d ?? diary();
  return DiaryTimelineTile(
    diary: diarySummaryFromDiary(value),
    stamp: value.time,
    dayStart: dayStart,
    breakBefore: breakBefore,
    place: place,
    selecting: selecting,
    selected: selected,
    hasAbove: hasAbove,
    moodBelow: moodBelow,
  );
}

void main() {
  late Directory mediaDirectory;
  setUpAll(() {
    mediaDirectory = Directory.systemTemp.createTempSync('moodiary-media-');
    PlatformService.get().applicationSupportPath = mediaDirectory.path;
  });
  tearDownAll(() => mediaDirectory.deleteSync(recursive: true));

  testWidgets('day column shows the day number only on the day start', (
    t,
  ) async {
    await t.pumpWidget(wrap(tile(dayStart: true)));
    expect(find.text('20'), findsOneWidget);

    await t.pumpWidget(wrap(tile(dayStart: false)));
    expect(find.text('20'), findsNothing);
  });

  testWidgets('shows the clock time of the grouping stamp', (t) async {
    await t.pumpWidget(wrap(tile()));
    expect(find.textContaining('9:15'), findsOneWidget);
  });

  testWidgets('selection mark leaves room for the preview', (t) async {
    await t.pumpWidget(
      wrap(
        tile(
          d: diary(
            text: 'A long preview that should leave room for the mark ' * 20,
          ),
          selecting: true,
          selected: true,
        ),
      ),
    );
    expect(find.byType(MSelectMark), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(
      t.getTopRight(find.textContaining('A long preview')).dx,
      lessThan(t.getTopLeft(find.byType(MSelectMark)).dx),
    );
  });

  testWidgets('unselected entries still get an empty mark', (t) async {
    await t.pumpWidget(wrap(tile(selecting: true)));
    expect(find.byType(MSelectMark), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsNothing);
  });

  testWidgets('meta shows the place and microphone below the video cell', (
    t,
  ) async {
    await t.pumpWidget(
      wrap(
        tile(
          d: diary(
            audio: const ['a.m4a'],
            video: const ['video-1.mp4'],
          ).copyWith(aspect: 0.75),
          place: place(),
        ),
      ),
    );
    final cell = find.byType(DiaryMediaCell);
    final size = t.getSize(cell);
    expect(size.width, greaterThan(size.height));
    expect(size.height, lessThanOrEqualTo(148));
    expect(find.byIcon(LucideIcons.video), findsOneWidget);
    expect(find.textContaining('厦门 环岛路'), findsOneWidget);
    expect(
      t.getTopLeft(find.byIcon(LucideIcons.mic)).dy,
      greaterThan(t.getBottomLeft(cell).dy),
    );
  });

  testWidgets('timeline media uses three compact columns', (t) async {
    for (final count in [2, 5]) {
      await t.pumpWidget(
        wrap(
          tile(
            d: diary().copyWith(
              imageName: List.generate(count, (index) => '$index.jpg'),
            ),
          ),
        ),
      );
      final cells = find.byType(DiaryMediaCell);
      final first = t.getRect(cells.first);
      expect(cells, findsNWidgets(count.clamp(0, 3)));
      expect(
        find.descendant(
          of: find.byType(DiaryTimelineTile),
          matching: find.byType(LayoutBuilder),
        ),
        findsOneWidget,
      );
      expect(
        t.widget<DiaryMediaCell>(cells.first).width,
        closeTo(first.width, 0.01),
      );
      expect(first.height, lessThanOrEqualTo(84));
      expect(t.getRect(cells.at(1)).left - first.right, closeTo(4, 0.01));
      expect(find.text('+2'), count == 5 ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('empty entries omit the preview and keep the timestamp', (
    t,
  ) async {
    await t.pumpWidget(wrap(tile(d: diary(text: ''))));
    expect(t.takeException(), isNull);
    expect(find.byType(DiaryPreviewText), findsNothing);
    expect(find.textContaining('9:15'), findsOneWidget);
  });

  for (final (upper, lower) in <(DiaryMood?, DiaryMood?)>[
    (.bad, .good),
    (null, .good),
    (.good, null),
  ]) {
    testWidgets('the axis does not jump colour at the seam: $upper -> $lower', (
      t,
    ) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(240, 800);
      addTearDown(t.view.reset);

      const boundaryKey = ValueKey('axis-probe');
      final top = diary(mood: upper);
      final bottom = diary(mood: lower);

      await t.pumpWidget(
        wrap(
          RepaintBoundary(
            key: boundaryKey,
            child: Column(
              mainAxisSize: .min,
              children: [
                DiaryTimelineTile(
                  key: const ValueKey('a'),
                  diary: diarySummaryFromDiary(top),
                  stamp: top.time,
                  dayStart: true,
                  breakBefore: false,
                  moodBelow: bottom.mood,
                  hasBelow: true,
                ),
                DiaryTimelineTile(
                  key: const ValueKey('b'),
                  diary: diarySummaryFromDiary(bottom),
                  stamp: bottom.time,
                  dayStart: true,
                  breakBefore: false,
                  hasAbove: true,
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      final seam = t.getBottomLeft(find.byKey(const ValueKey('a'))).dy;
      final boundary =
          t.renderObject(find.byKey(boundaryKey)) as RenderRepaintBoundary;
      // toImage never completes under fake async; it must run inside runAsync.
      final data = await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: .rawRgba);
        return (bytes: bytes!, width: image.width);
      });
      final bytes = data!.bytes;
      final width = data.width;

      // Axis center x: midpoint of date column 28 + gap 6 + axis column 16.
      const axisX = 42;
      (int, int, int) pixelAt(int y) {
        final offset = (y * width + axisX) * 4;
        return (
          bytes.getUint8(offset),
          bytes.getUint8(offset + 1),
          bytes.getUint8(offset + 2),
        );
      }

      final above = pixelAt(seam.round() - 3);
      final below = pixelAt(seam.round() + 3);
      final delta = [
        (above.$1 - below.$1).abs(),
        (above.$2 - below.$2).abs(),
        (above.$3 - below.$3).abs(),
      ].reduce((a, b) => a > b ? a : b);

      expect(
        delta,
        lessThan(40),
        reason: '接缝两侧轴线颜色应当连续，实测 above=$above below=$below',
      );
    });
  }

  testWidgets(
    'unset axis is hollow, outline-variant above, fading into the next mood',
    (t) async {
      for (final big in [true, false]) {
        await t.pumpWidget(
          wrap(
            tile(
              d: diary().copyWith(
                content: MarkdownToTiptap.convert('# Heading')!,
                contentText: 'Heading',
              ),
              dayStart: big,
              hasAbove: true,
              moodBelow: .great,
            ),
          ),
        );
        final finder = find
            .descendant(
              of: find.byType(DiaryTimelineTile),
              matching: find.byType(CustomPaint),
            )
            .first;
        final painter = t.widget<CustomPaint>(finder).painter!;
        final size = t.getSize(finder);
        final scheme = t.element(find.byType(DiaryTimelineTile)).theme.colors;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..drawColor(scheme.background, BlendMode.src)
          ..scale(4);
        painter.paint(canvas, size);
        final picture = recorder.endRecording();
        final image = await t.runAsync(
          () => picture.toImage(
            (size.width * 4).ceil(),
            (size.height * 4).ceil(),
          ),
        );
        final bytes = await t.runAsync(
          () => image!.toByteData(format: .rawRgba),
        );
        final width = image!.width;
        Color pixel(double x, double y) {
          final offset = ((y * 4).floor() * width + (x * 4).floor()) * 4;
          return Color.fromARGB(
            bytes!.getUint8(offset + 3),
            bytes.getUint8(offset),
            bytes.getUint8(offset + 1),
            bytes.getUint8(offset + 2),
          );
        }

        final context = t.element(find.byType(DiaryTimelineTile));
        final style = DiaryPreviewText.headingStyleOf(context);
        // Tile margin 4 + content padding 5 + half the title's first line.
        final dotY = 4 + 5 + diaryScaledLineHeight(context, style) / 2;
        expect(pixel(42, dotY), scheme.background, reason: 'hollow center');
        expect(
          pixel(42, dotY + (big ? 5 : 3.5)).toARGB32(),
          Color.alphaBlend(scheme.border, scheme.background).toARGB32(),
        );
        expect(
          pixel(42, 1).toARGB32(),
          Color.alphaBlend(scheme.divider, scheme.background).toARGB32(),
        );
        expect(
          pixel(42, size.height - 2),
          isSameColorAs(
            DiaryMood.great.colorOf(t.element(find.byType(DiaryTimelineTile))),
            threshold: 0.08,
          ),
        );
        image.dispose();
        picture.dispose();
      }
    },
  );

  testWidgets('mood colors are pairwise distinct', (t) async {
    final colors = {
      for (final m in DiaryMood.values)
        MoodPalette.classic.color(
          m,
          buildMuiTheme(brightness: Brightness.light).colors,
        ),
    };
    expect(colors.length, DiaryMood.values.length);
  });

  testWidgets('天气图标取和风天气码，不是通用的云', (tester) async {
    // 101 is QWeather's code for "cloudy".
    await tester.pumpWidget(
      wrap(
        tile(
          d: diary(
            weather: const DiaryWeather(icon: '101', temp: '26', text: '多云'),
          ),
        ),
      ),
    );
    expect(find.byIcon(qweatherIcon('101')!), findsOneWidget);
    expect(find.byIcon(LucideIcons.cloud), findsNothing);
    expect(find.textContaining('26°'), findsOneWidget);
  });

  testWidgets('认不出的天气码退回通用的云', (tester) async {
    await tester.pumpWidget(
      wrap(
        tile(
          d: diary(
            weather: const DiaryWeather(icon: 'nope', temp: '26', text: '?'),
          ),
        ),
      ),
    );
    expect(find.byIcon(LucideIcons.cloud), findsOneWidget);
  });
}
