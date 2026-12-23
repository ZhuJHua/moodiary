import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_models/moodiary_models.dart';

class DiaryListRow {
  const DiaryListRow({
    required this.id,
    required this.title,
    required this.time,
    this.excerpt = '',
    this.categoryId,
    this.mood,
    this.weatherIcon,
    this.weatherText,
    this.placeName,
    this.cover,
    this.words = 0,
    this.imageCount = 0,
    this.videoCount = 0,
    this.audioCount = 0,
    this.fileCount = 0,
  });

  factory DiaryListRow.fromSummary(DiarySummary diary, String? place) {
    final (title, excerpt) = _splitText(diary.heading, diary.contentPreview);
    return DiaryListRow(
      id: diary.id,
      title: title,
      excerpt: excerpt,
      time: diary.time.toLocal(),
      mood: diary.mood,
      weatherIcon: diary.weatherIcon,
      placeName: place,
      cover: diary.visualMedia.firstOrNull,
      imageCount: diary.imageCount,
      videoCount: diary.videoCount,
      audioCount: diary.audioCount,
      fileCount: diary.fileCount,
    );
  }

  static (String title, String excerpt) _splitText(
    String heading,
    String preview,
  ) {
    if (heading.trim().isNotEmpty) {
      return (heading.trim(), preview.trim().replaceAll('\n', ' '));
    }
    final lines = preview
        .trim()
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return ('', '');
    return (lines.first, lines.skip(1).join(' '));
  }

  factory DiaryListRow.fromDiary(
    Diary diary,
    String? place, {
    String? markedExcerpt,
    bool countWords = false,
  }) {
    final heading = TiptapContent.extractLeadHeading(diary.content);
    final text = MediaMarkup.body(diary.contentText).trim();
    final first = text.split('\n').first;
    final title = heading.isEmpty ? first : heading;
    final plain = markedExcerpt
        ?.replaceAll(searchHitStart, '')
        .replaceAll(searchHitEnd, '')
        .trim();
    final showSnippet =
        plain != null &&
        plain.isNotEmpty &&
        (title.isEmpty || !plain.startsWith(title));
    final image = diary.imageName.firstOrNull,
        cover = image ?? diary.videoName.firstOrNull;
    return DiaryListRow(
      words: countWords ? TiptapContent.countCharacters(diary.contentText) : 0,
      categoryId: diary.categoryId,
      id: diary.id,
      title: title,
      excerpt: showSnippet
          ? markedExcerpt!.replaceAll('\n', ' ')
          : (text.startsWith(title) ? text.substring(title.length) : text)
                .trim()
                .replaceAll('\n', ' '),
      time: diary.time.toLocal(),
      mood: diary.mood,
      weatherIcon: diary.weather?.icon,
      weatherText: diary.weather?.text,
      placeName: place,
      imageCount: diary.imageName.length,
      videoCount: diary.videoName.length,
      audioCount: diary.audioName.length,
      fileCount: diary.fileName.length,
      cover: cover == null
          ? null
          : DiaryVisualMedia(name: cover, isVideo: image == null),
    );
  }

  final String id;
  final String? categoryId;
  final String title;
  final String excerpt;
  final DateTime time;
  final DiaryMood? mood;
  final String? weatherIcon;
  final String? weatherText;
  final String? placeName;
  final DiaryVisualMedia? cover;
  final int words;
  final int imageCount;
  final int videoCount;
  final int audioCount;
  final int fileCount;
}
