// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'diary.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Diary _$DiaryFromJson(Map<String, dynamic> json) => _Diary(
  id: json['id'] as String,
  categoryId: json['categoryId'] as String?,
  content: json['content'] as String,
  contentText: json['contentText'] as String,
  time: const UtcDateTimeConverter().fromJson(json['time'] as String),
  lastModified: const UtcDateTimeConverter().fromJson(
    json['lastModified'] as String,
  ),
  show: json['show'] as bool,
  mood: $enumDecodeNullable(_$DiaryMoodEnumMap, json['mood']),
  weather: json['weather'] == null
      ? null
      : DiaryWeather.fromJson(json['weather'] as Map<String, dynamic>),
  imageName: (json['imageName'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  audioName: (json['audioName'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  videoName: (json['videoName'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  fileName:
      (json['fileName'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  tagIds:
      (json['tagIds'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  placeId: json['placeId'] as String?,
  type: json['type'] as String,
  aspect: (json['aspect'] as num?)?.toDouble(),
  background: json['background'] as String?,
);

Map<String, dynamic> _$DiaryToJson(_Diary instance) => <String, dynamic>{
  'id': instance.id,
  'categoryId': instance.categoryId,
  'content': instance.content,
  'contentText': instance.contentText,
  'time': const UtcDateTimeConverter().toJson(instance.time),
  'lastModified': const UtcDateTimeConverter().toJson(instance.lastModified),
  'show': instance.show,
  'mood': _$DiaryMoodEnumMap[instance.mood],
  'weather': instance.weather,
  'imageName': instance.imageName,
  'audioName': instance.audioName,
  'videoName': instance.videoName,
  'fileName': instance.fileName,
  'tagIds': instance.tagIds,
  'placeId': instance.placeId,
  'type': instance.type,
  'aspect': instance.aspect,
  'background': instance.background,
};

const _$DiaryMoodEnumMap = {
  DiaryMood.awful: 'awful',
  DiaryMood.bad: 'bad',
  DiaryMood.okay: 'okay',
  DiaryMood.good: 'good',
  DiaryMood.great: 'great',
};
