import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import 'diary_meta.dart';
import 'diary_mood.dart';
import 'diary_type.dart';
import 'utc_date_time_converter.dart';

part 'diary.freezed.dart';
part 'diary.g.dart';

@freezed
abstract class Diary with _$Diary {
  const factory Diary({
    required String id,
    String? categoryId,
    required String content,
    required String contentText,
    @UtcDateTimeConverter() required DateTime time,
    @UtcDateTimeConverter() required DateTime lastModified,
    required bool show,
    DiaryMood? mood,
    DiaryWeather? weather,
    required List<String> imageName,
    required List<String> audioName,
    required List<String> videoName,
    @Default(<String>[]) List<String> fileName,
    @Default(<String>[]) List<String> tagIds,

    String? placeId,
    required String type,
    double? aspect,

    /// 文章背景预设 id（见 moodiary_diary 的 ArticleBackgrounds）；null 表示无背景。
    String? background,
  }) = _Diary;

  const Diary._();

  factory Diary.create({
    String? categoryId,
    required String content,
    required String contentText,
    DiaryMood? mood,
    DiaryWeather? weather,
    required List<String> imageName,
    required List<String> audioName,
    required List<String> videoName,
    List<String> tagIds = const [],
    String? placeId,
    required DiaryType type,
    double? aspect,
  }) {
    return Diary(
      id: uuidV7(),
      categoryId: categoryId,
      content: content,
      contentText: contentText,
      time: .timestamp(),
      lastModified: .timestamp(),
      show: true,
      mood: mood,
      weather: weather,
      imageName: imageName,
      audioName: audioName,
      videoName: videoName,
      tagIds: tagIds,
      placeId: placeId,
      type: type.value,
      aspect: aspect,
    );
  }

  factory Diary.empty({required DiaryType type}) {
    return Diary(
      id: uuidV7(),
      content: '',
      contentText: '',
      time: .timestamp(),
      lastModified: .timestamp(),
      show: true,
      mood: null,
      imageName: [],
      audioName: [],
      videoName: [],
      type: type.value,
    );
  }

  factory Diary.fromJson(Map<String, dynamic> json) => _$DiaryFromJson(json);
}
