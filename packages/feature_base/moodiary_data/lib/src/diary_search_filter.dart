import 'package:moodiary_models/moodiary_models.dart';

class DiarySearchFilter {
  const DiarySearchFilter({
    this.categoryId,
    this.tagName,
    this.placeId,
    this.mood,
    this.start,
    this.endExclusive,
  });

  final String? categoryId, tagName, placeId;
  final DiaryMood? mood;
  final DateTime? start, endExclusive;
}
