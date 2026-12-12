import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/presentation/widget/diary_card_parts.dart';
import 'package:moodiary_diary/src/presentation/widget/feed_tile.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

DiarySummary diary({
  String text = 'body',
  DiaryMood? mood,
  List<String> images = const [],
  List<String> videos = const [],
  List<String> audios = const [],
  DiaryWeather? weather,
}) => diarySummaryFromDiary(
  Diary(
    id: 'test',
    content: TiptapContent.ensureMedia(
      TiptapContent.wrapPlainText(text),
      images: images,
      audios: audios,
      videos: videos,
    ),
    contentText: text,
    time: DateTime(2026, 7, 20, 9, 15),
    lastModified: DateTime(2026, 7, 20, 9, 15),
    show: true,
    mood: mood,
    weather: weather,
    imageName: images,
    audioName: audios,
    videoName: videos,
    type: DiaryType.tiptap.value,
  ),
);

Place place() => Place(
  id: 'p',
  name: '厦门 环岛路',
  latitude: 1,
  longitude: 2,
  lastModified: DateTime(2026),
);

Widget wrap(Widget child) => TranslationProvider(
  child: MuiTestApp(
    home: MScaffold(body: ListView(children: [child])),
  ),
);

void main() {
  late Directory mediaDirectory;
  setUpAll(() {
    mediaDirectory = Directory.systemTemp.createTempSync('moodiary-media-');
    PlatformService.get().applicationSupportPath = mediaDirectory.path;
  });
  tearDownAll(() => mediaDirectory.deleteSync(recursive: true));

  testWidgets('renders text-only entry inside a ListView without error', (
    t,
  ) async {
    await t.pumpWidget(wrap(DiaryFeedTile(diary: diary(text: '正文在这'))));
    expect(t.takeException(), isNull);
    expect(find.textContaining('正文在这', findRichText: true), findsOneWidget);
  });

  testWidgets('media reduces the preview from six lines to four', (t) async {
    for (final images in [
      <String>[],
      ['cover.jpg'],
    ]) {
      await t.pumpWidget(wrap(DiaryFeedTile(diary: diary(images: images))));
      final preview = t.widget<DiaryPreviewText>(find.byType(DiaryPreviewText));
      expect(preview.maxLines, images.isEmpty ? 6 : 4);
    }
  });

  testWidgets('meta line carries date, weather and place in one line', (
    t,
  ) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(
            weather: const DiaryWeather(icon: '100', temp: '26', text: '晴'),
          ),
          place: place(),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    final meta = t.widget<Text>(find.textContaining('26°'));
    expect(find.byIcon(qweatherIcon('100')!), findsOneWidget);
    expect(meta.textSpan!.toPlainText(), contains('厦门 环岛路'));
    expect(meta.maxLines, 1);
    expect(meta.overflow, TextOverflow.ellipsis);
    expect(meta.textSpan!.toPlainText(), isNot(contains('晴')));
  });

  testWidgets('weather without a temperature shows the icon only', (t) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(
            weather: const DiaryWeather(icon: '100', text: '晴'),
          ),
        ),
      ),
    );
    expect(find.byIcon(qweatherIcon('100')!), findsOneWidget);
    expect(find.textContaining('晴'), findsNothing);
    expect(find.textContaining('°'), findsNothing);
  });

  testWidgets('metadata without weather uses plain text', (tester) async {
    await tester.pumpWidget(
      wrap(DiaryFeedTile(diary: diary(), place: place())),
    );
    final metadata = tester.widget<Text>(find.textContaining(place().name));
    expect(metadata.data, endsWith(' · ${place().name}'));
    expect(metadata.textSpan, isNull);
    expect(metadata.maxLines, 1);
    expect(metadata.overflow, TextOverflow.ellipsis);
  });

  testWidgets('selection mark leaves room for the preview', (t) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(
            text: 'A long preview that should leave room for the mark ' * 20,
          ),
          selecting: true,
          selected: true,
        ),
      ),
    );
    expect(find.byType(MSelectMark), findsOneWidget);
    expect(t.widget<MSelectMark>(find.byType(MSelectMark)).onMedia, isFalse);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(
      t.getTopRight(find.textContaining('A long preview')).dx,
      lessThan(t.getTopLeft(find.byType(MSelectMark)).dx),
    );
  });

  testWidgets('selection mark uses the media style over a photo', (t) async {
    for (final text in ['', 'Photo caption']) {
      await t.pumpWidget(
        wrap(
          DiaryFeedTile(
            diary: diary(text: text, images: const ['cover.jpg']),
            selecting: true,
          ),
        ),
      );
      final mark = find.byType(MSelectMark);
      final bounds = t.getRect(find.byType(DiaryMediaCell));
      expect(t.widget<MSelectMark>(mark).onMedia, isTrue);
      expect(bounds.contains(t.getTopLeft(mark)), isTrue);
      expect(bounds.contains(t.getBottomRight(mark)), isTrue);
    }
  });

  testWidgets('audio-only entry shows a microphone', (t) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(text: '', audios: const ['a.m4a']),
          selecting: true,
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.byIcon(LucideIcons.mic), findsOneWidget);
    expect(find.byType(DiaryPreviewText), findsNothing);
    expect(
      t.getTopRight(find.byIcon(LucideIcons.mic)).dx,
      lessThan(t.getTopLeft(find.byType(MSelectMark)).dx),
    );
  });

  testWidgets(
    'feed uses right square thumb for single media and 3-column grid for multi',
    (t) async {
      await t.pumpWidget(
        wrap(
          DiaryFeedTile(
            diary: diary(images: const ['0.jpg']).copyWith(aspect: 2),
          ),
        ),
      );
      final singleCell = find.byType(DiaryMediaCell);
      final singleRect = t.getRect(singleCell);
      final previewRect = t.getRect(find.byType(DiaryPreviewText));
      expect(singleRect.width, closeTo(76, 0.01));
      expect(singleRect.height, closeTo(76, 0.01));
      expect(singleRect.left, greaterThan(previewRect.right));

      for (final count in [2, 3]) {
        await t.pumpWidget(
          wrap(
            DiaryFeedTile(
              diary: diary(
                images: List.generate(count, (index) => '$index.jpg'),
              ).copyWith(aspect: 2),
            ),
          ),
        );
        final cells = find.byType(DiaryMediaCell);
        final first = t.getRect(cells.at(0));
        final second = t.getRect(cells.at(1));
        expect(cells, findsNWidgets(count));
        for (var index = 0; index < count; index++) {
          final cell = cells.at(index);
          expect(
            t.widget<DiaryMediaCell>(cell).width,
            closeTo(t.getSize(cell).width, 0.01),
          );
        }
        expect(second.left - first.right, closeTo(4, 0.01));
        expect(first.top, second.top);
        expect(first.size, second.size);
        expect(first.height, lessThanOrEqualTo(count == 2 ? 96 : 88));
        expect(
          first.top,
          greaterThan(t.getRect(find.byType(DiaryPreviewText)).bottom),
        );
      }
    },
  );

  testWidgets('photo-only feed cards fill card width for 1, 2 and 3+ media', (
    t,
  ) async {
    for (final count in [1, 2, 3]) {
      await t.pumpWidget(
        wrap(
          DiaryFeedTile(
            diary: diary(
              text: '',
              images: List.generate(count, (index) => '$index.jpg'),
            ).copyWith(aspect: 0.75),
          ),
        ),
      );
      final tileRect = t.getRect(find.byType(DiaryFeedTile));
      // margin 8 + padding 10 on each side => inner width = tileWidth - 36
      final expectedInnerWidth = tileRect.width - 36;
      final cells = find.byType(DiaryMediaCell);
      expect(cells, findsNWidgets(count));
      final first = t.getRect(cells.first);
      if (count == 1) {
        expect(first.width, closeTo(expectedInnerWidth, 0.01));
        expect(first.height, lessThanOrEqualTo(176));
      } else if (count == 2) {
        final second = t.getRect(cells.at(1));
        expect(second.right - first.left, closeTo(expectedInnerWidth, 0.01));
        expect(first.size, second.size);
        expect(first.height, lessThanOrEqualTo(144));
      } else {
        final second = t.getRect(cells.at(1));
        final third = t.getRect(cells.at(2));
        expect(second.right - first.left, closeTo(expectedInnerWidth, 0.01));
        expect(first.bottom, closeTo(third.bottom, 0.01));
        expect(first.height, lessThanOrEqualTo(156));
      }
    }
  });

  testWidgets('more than three media cells collapse into a +N overlay', (
    t,
  ) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(
            images: const ['1.jpg', '2.jpg', '3.jpg', '4.jpg', '5.jpg'],
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.text('+2'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(3));
  });

  testWidgets('audio stays visible when the entry also has images', (t) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(images: const ['1.jpg'], audios: const ['a.m4a']),
        ),
      ),
    );
    expect(find.byIcon(LucideIcons.mic), findsOneWidget);
  });

  testWidgets('the shown timestamp follows the sort key', (t) async {
    final d = diarySummaryFromDiary(
      Diary(
        id: 'x',
        content: TiptapContent.wrapPlainText('body'),
        contentText: 'body',
        time: DateTime(2026, 7, 1, 9, 15),
        lastModified: DateTime(2026, 8, 20, 21, 30),
        show: true,
        mood: null,
        imageName: const [],
        audioName: const [],
        videoName: const [],
        type: DiaryType.tiptap.value,
      ),
    );

    await t.pumpWidget(wrap(DiaryFeedTile(diary: d, sort: .timeDesc)));
    expect(find.textContaining('7/1', findRichText: true), findsOneWidget);

    await t.pumpWidget(wrap(DiaryFeedTile(diary: d, sort: .lastModifiedDesc)));
    expect(find.textContaining('8/20', findRichText: true), findsOneWidget);
  });

  testWidgets('video takes the first cell and carries a video mark', (t) async {
    await t.pumpWidget(
      wrap(
        DiaryFeedTile(
          diary: diary(videos: const ['video-1.mp4'], images: const ['1.jpg']),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.byIcon(LucideIcons.video), findsOneWidget);
    expect(
      t.widget<DiaryMediaCell>(find.byType(DiaryMediaCell).first).media.isVideo,
      isTrue,
    );
  });
}
