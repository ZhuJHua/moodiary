// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'dashboard_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DayWriting {

 int get count; int get words; int get level; List<String> get ids; String? get coverName; bool get coverIsVideo; String? get categoryId; String get preview; DiaryMood? get mood;
/// Create a copy of DayWriting
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DayWritingCopyWith<DayWriting> get copyWith => _$DayWritingCopyWithImpl<DayWriting>(this as DayWriting, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DayWriting;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DayWriting&&(identical(other.count, _this.count) || other.count == _this.count)&&(identical(other.words, _this.words) || other.words == _this.words)&&(identical(other.level, _this.level) || other.level == _this.level)&&const DeepCollectionEquality().equals(other.ids, _this.ids)&&(identical(other.coverName, _this.coverName) || other.coverName == _this.coverName)&&(identical(other.coverIsVideo, _this.coverIsVideo) || other.coverIsVideo == _this.coverIsVideo)&&(identical(other.categoryId, _this.categoryId) || other.categoryId == _this.categoryId)&&(identical(other.preview, _this.preview) || other.preview == _this.preview)&&(identical(other.mood, _this.mood) || other.mood == _this.mood));
}


@override
int get hashCode {
  final _this = this as DayWriting;
  return Object.hash(runtimeType,_this.count,_this.words,_this.level,const DeepCollectionEquality().hash(_this.ids),_this.coverName,_this.coverIsVideo,_this.categoryId,_this.preview,_this.mood);
}

@override
String toString() {
  final _this = this as DayWriting;
  return 'DayWriting(count: ${_this.count}, words: ${_this.words}, level: ${_this.level}, ids: ${_this.ids}, coverName: ${_this.coverName}, coverIsVideo: ${_this.coverIsVideo}, categoryId: ${_this.categoryId}, preview: ${_this.preview}, mood: ${_this.mood})';
}


}

/// @nodoc
abstract mixin class $DayWritingCopyWith<$Res>  {
  factory $DayWritingCopyWith(DayWriting value, $Res Function(DayWriting) _then) = _$DayWritingCopyWithImpl;
@useResult
$Res call({
 int count, int words, int level, List<String> ids, String? coverName, bool coverIsVideo, String? categoryId, String preview, DiaryMood? mood
});




}
/// @nodoc
class _$DayWritingCopyWithImpl<$Res>
    implements $DayWritingCopyWith<$Res> {
  _$DayWritingCopyWithImpl(this._self, this._then);

  final DayWriting _self;
  final $Res Function(DayWriting) _then;

/// Create a copy of DayWriting
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? count = null,Object? words = null,Object? level = null,Object? ids = null,Object? coverName = freezed,Object? coverIsVideo = null,Object? categoryId = freezed,Object? preview = null,Object? mood = freezed,}) {
  return _then(DayWriting(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,ids: null == ids ? _self.ids : ids // ignore: cast_nullable_to_non_nullable
as List<String>,coverName: freezed == coverName ? _self.coverName : coverName // ignore: cast_nullable_to_non_nullable
as String?,coverIsVideo: null == coverIsVideo ? _self.coverIsVideo : coverIsVideo // ignore: cast_nullable_to_non_nullable
as bool,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,preview: null == preview ? _self.preview : preview // ignore: cast_nullable_to_non_nullable
as String,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as DiaryMood?,
  ));
}

}



/// @nodoc


class _DayWriting implements DayWriting {
  const _DayWriting({required this.count, required this.words, required this.level, required  List<String> ids, required this.coverName, required this.coverIsVideo, required this.categoryId, required this.preview, this.mood}): _ids = ids;
  

@override final  int count;
@override final  int words;
@override final  int level;
 final  List<String> _ids;
@override List<String> get ids {
  if (_ids is EqualUnmodifiableListView) return _ids;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ids);
}

@override final  String? coverName;
@override final  bool coverIsVideo;
@override final  String? categoryId;
@override final  String preview;
@override final  DiaryMood? mood;

/// Create a copy of DayWriting
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DayWritingCopyWith<_DayWriting> get copyWith => __$DayWritingCopyWithImpl<_DayWriting>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DayWriting&&(identical(other.count, count) || other.count == count)&&(identical(other.words, words) || other.words == words)&&(identical(other.level, level) || other.level == level)&&const DeepCollectionEquality().equals(other.ids, _ids)&&(identical(other.coverName, coverName) || other.coverName == coverName)&&(identical(other.coverIsVideo, coverIsVideo) || other.coverIsVideo == coverIsVideo)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.preview, preview) || other.preview == preview)&&(identical(other.mood, mood) || other.mood == mood));
}


@override
int get hashCode {
    return Object.hash(runtimeType,count,words,level,const DeepCollectionEquality().hash(_ids),coverName,coverIsVideo,categoryId,preview,mood);
}

@override
String toString() {
    return 'DayWriting(count: $count, words: $words, level: $level, ids: $ids, coverName: $coverName, coverIsVideo: $coverIsVideo, categoryId: $categoryId, preview: $preview, mood: $mood)';
}


}

/// @nodoc
abstract mixin class _$DayWritingCopyWith<$Res> implements $DayWritingCopyWith<$Res> {
  factory _$DayWritingCopyWith(_DayWriting value, $Res Function(_DayWriting) _then) = __$DayWritingCopyWithImpl;
@override @useResult
$Res call({
 int count, int words, int level, List<String> ids, String? coverName, bool coverIsVideo, String? categoryId, String preview, DiaryMood? mood
});




}
/// @nodoc
class __$DayWritingCopyWithImpl<$Res>
    implements _$DayWritingCopyWith<$Res> {
  __$DayWritingCopyWithImpl(this._self, this._then);

  final _DayWriting _self;
  final $Res Function(_DayWriting) _then;

/// Create a copy of DayWriting
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? count = null,Object? words = null,Object? level = null,Object? ids = null,Object? coverName = freezed,Object? coverIsVideo = null,Object? categoryId = freezed,Object? preview = null,Object? mood = freezed,}) {
  return _then(_DayWriting(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,words: null == words ? _self.words : words // ignore: cast_nullable_to_non_nullable
as int,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as int,ids: null == ids ? _self._ids : ids // ignore: cast_nullable_to_non_nullable
as List<String>,coverName: freezed == coverName ? _self.coverName : coverName // ignore: cast_nullable_to_non_nullable
as String?,coverIsVideo: null == coverIsVideo ? _self.coverIsVideo : coverIsVideo // ignore: cast_nullable_to_non_nullable
as bool,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,preview: null == preview ? _self.preview : preview // ignore: cast_nullable_to_non_nullable
as String,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as DiaryMood?,
  ));
}


}

/// @nodoc
mixin _$DashboardStats {

 int get journalDays; int get diaryCount; int get wordCount; int get categoryCount; int get streakDays; int get thisMonthCount; int get tagCount; Map<DateTime, DayWriting> get byDay; int get lastYearCount;
/// Create a copy of DashboardStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DashboardStatsCopyWith<DashboardStats> get copyWith => _$DashboardStatsCopyWithImpl<DashboardStats>(this as DashboardStats, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DashboardStats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DashboardStats&&(identical(other.journalDays, _this.journalDays) || other.journalDays == _this.journalDays)&&(identical(other.diaryCount, _this.diaryCount) || other.diaryCount == _this.diaryCount)&&(identical(other.wordCount, _this.wordCount) || other.wordCount == _this.wordCount)&&(identical(other.categoryCount, _this.categoryCount) || other.categoryCount == _this.categoryCount)&&(identical(other.streakDays, _this.streakDays) || other.streakDays == _this.streakDays)&&(identical(other.thisMonthCount, _this.thisMonthCount) || other.thisMonthCount == _this.thisMonthCount)&&(identical(other.tagCount, _this.tagCount) || other.tagCount == _this.tagCount)&&const DeepCollectionEquality().equals(other.byDay, _this.byDay)&&(identical(other.lastYearCount, _this.lastYearCount) || other.lastYearCount == _this.lastYearCount));
}


@override
int get hashCode {
  final _this = this as DashboardStats;
  return Object.hash(runtimeType,_this.journalDays,_this.diaryCount,_this.wordCount,_this.categoryCount,_this.streakDays,_this.thisMonthCount,_this.tagCount,const DeepCollectionEquality().hash(_this.byDay),_this.lastYearCount);
}

@override
String toString() {
  final _this = this as DashboardStats;
  return 'DashboardStats(journalDays: ${_this.journalDays}, diaryCount: ${_this.diaryCount}, wordCount: ${_this.wordCount}, categoryCount: ${_this.categoryCount}, streakDays: ${_this.streakDays}, thisMonthCount: ${_this.thisMonthCount}, tagCount: ${_this.tagCount}, byDay: ${_this.byDay}, lastYearCount: ${_this.lastYearCount})';
}


}

/// @nodoc
abstract mixin class $DashboardStatsCopyWith<$Res>  {
  factory $DashboardStatsCopyWith(DashboardStats value, $Res Function(DashboardStats) _then) = _$DashboardStatsCopyWithImpl;
@useResult
$Res call({
 int journalDays, int diaryCount, int wordCount, int categoryCount, int streakDays, int thisMonthCount, int tagCount, Map<DateTime, DayWriting> byDay, int lastYearCount
});




}
/// @nodoc
class _$DashboardStatsCopyWithImpl<$Res>
    implements $DashboardStatsCopyWith<$Res> {
  _$DashboardStatsCopyWithImpl(this._self, this._then);

  final DashboardStats _self;
  final $Res Function(DashboardStats) _then;

/// Create a copy of DashboardStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? journalDays = null,Object? diaryCount = null,Object? wordCount = null,Object? categoryCount = null,Object? streakDays = null,Object? thisMonthCount = null,Object? tagCount = null,Object? byDay = null,Object? lastYearCount = null,}) {
  return _then(DashboardStats(
journalDays: null == journalDays ? _self.journalDays : journalDays // ignore: cast_nullable_to_non_nullable
as int,diaryCount: null == diaryCount ? _self.diaryCount : diaryCount // ignore: cast_nullable_to_non_nullable
as int,wordCount: null == wordCount ? _self.wordCount : wordCount // ignore: cast_nullable_to_non_nullable
as int,categoryCount: null == categoryCount ? _self.categoryCount : categoryCount // ignore: cast_nullable_to_non_nullable
as int,streakDays: null == streakDays ? _self.streakDays : streakDays // ignore: cast_nullable_to_non_nullable
as int,thisMonthCount: null == thisMonthCount ? _self.thisMonthCount : thisMonthCount // ignore: cast_nullable_to_non_nullable
as int,tagCount: null == tagCount ? _self.tagCount : tagCount // ignore: cast_nullable_to_non_nullable
as int,byDay: null == byDay ? _self.byDay : byDay // ignore: cast_nullable_to_non_nullable
as Map<DateTime, DayWriting>,lastYearCount: null == lastYearCount ? _self.lastYearCount : lastYearCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}



/// @nodoc


class _DashboardStats implements DashboardStats {
  const _DashboardStats({required this.journalDays, required this.diaryCount, required this.wordCount, required this.categoryCount, required this.streakDays, required this.thisMonthCount, required this.tagCount, required  Map<DateTime, DayWriting> byDay, required this.lastYearCount}): _byDay = byDay;
  

@override final  int journalDays;
@override final  int diaryCount;
@override final  int wordCount;
@override final  int categoryCount;
@override final  int streakDays;
@override final  int thisMonthCount;
@override final  int tagCount;
 final  Map<DateTime, DayWriting> _byDay;
@override Map<DateTime, DayWriting> get byDay {
  if (_byDay is EqualUnmodifiableMapView) return _byDay;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_byDay);
}

@override final  int lastYearCount;

/// Create a copy of DashboardStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DashboardStatsCopyWith<_DashboardStats> get copyWith => __$DashboardStatsCopyWithImpl<_DashboardStats>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DashboardStats&&(identical(other.journalDays, journalDays) || other.journalDays == journalDays)&&(identical(other.diaryCount, diaryCount) || other.diaryCount == diaryCount)&&(identical(other.wordCount, wordCount) || other.wordCount == wordCount)&&(identical(other.categoryCount, categoryCount) || other.categoryCount == categoryCount)&&(identical(other.streakDays, streakDays) || other.streakDays == streakDays)&&(identical(other.thisMonthCount, thisMonthCount) || other.thisMonthCount == thisMonthCount)&&(identical(other.tagCount, tagCount) || other.tagCount == tagCount)&&const DeepCollectionEquality().equals(other.byDay, _byDay)&&(identical(other.lastYearCount, lastYearCount) || other.lastYearCount == lastYearCount));
}


@override
int get hashCode {
    return Object.hash(runtimeType,journalDays,diaryCount,wordCount,categoryCount,streakDays,thisMonthCount,tagCount,const DeepCollectionEquality().hash(_byDay),lastYearCount);
}

@override
String toString() {
    return 'DashboardStats(journalDays: $journalDays, diaryCount: $diaryCount, wordCount: $wordCount, categoryCount: $categoryCount, streakDays: $streakDays, thisMonthCount: $thisMonthCount, tagCount: $tagCount, byDay: $byDay, lastYearCount: $lastYearCount)';
}


}

/// @nodoc
abstract mixin class _$DashboardStatsCopyWith<$Res> implements $DashboardStatsCopyWith<$Res> {
  factory _$DashboardStatsCopyWith(_DashboardStats value, $Res Function(_DashboardStats) _then) = __$DashboardStatsCopyWithImpl;
@override @useResult
$Res call({
 int journalDays, int diaryCount, int wordCount, int categoryCount, int streakDays, int thisMonthCount, int tagCount, Map<DateTime, DayWriting> byDay, int lastYearCount
});




}
/// @nodoc
class __$DashboardStatsCopyWithImpl<$Res>
    implements _$DashboardStatsCopyWith<$Res> {
  __$DashboardStatsCopyWithImpl(this._self, this._then);

  final _DashboardStats _self;
  final $Res Function(_DashboardStats) _then;

/// Create a copy of DashboardStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? journalDays = null,Object? diaryCount = null,Object? wordCount = null,Object? categoryCount = null,Object? streakDays = null,Object? thisMonthCount = null,Object? tagCount = null,Object? byDay = null,Object? lastYearCount = null,}) {
  return _then(_DashboardStats(
journalDays: null == journalDays ? _self.journalDays : journalDays // ignore: cast_nullable_to_non_nullable
as int,diaryCount: null == diaryCount ? _self.diaryCount : diaryCount // ignore: cast_nullable_to_non_nullable
as int,wordCount: null == wordCount ? _self.wordCount : wordCount // ignore: cast_nullable_to_non_nullable
as int,categoryCount: null == categoryCount ? _self.categoryCount : categoryCount // ignore: cast_nullable_to_non_nullable
as int,streakDays: null == streakDays ? _self.streakDays : streakDays // ignore: cast_nullable_to_non_nullable
as int,thisMonthCount: null == thisMonthCount ? _self.thisMonthCount : thisMonthCount // ignore: cast_nullable_to_non_nullable
as int,tagCount: null == tagCount ? _self.tagCount : tagCount // ignore: cast_nullable_to_non_nullable
as int,byDay: null == byDay ? _self._byDay : byDay // ignore: cast_nullable_to_non_nullable
as Map<DateTime, DayWriting>,lastYearCount: null == lastYearCount ? _self.lastYearCount : lastYearCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
