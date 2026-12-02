// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mood_insights.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MoodInsightEntry {

 String get id; DateTime get time; DiaryMood? get mood; String get preview;
/// Create a copy of MoodInsightEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoodInsightEntryCopyWith<MoodInsightEntry> get copyWith => _$MoodInsightEntryCopyWithImpl<MoodInsightEntry>(this as MoodInsightEntry, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MoodInsightEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MoodInsightEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.time, _this.time) || other.time == _this.time)&&(identical(other.mood, _this.mood) || other.mood == _this.mood)&&(identical(other.preview, _this.preview) || other.preview == _this.preview));
}


@override
int get hashCode {
  final _this = this as MoodInsightEntry;
  return Object.hash(runtimeType,_this.id,_this.time,_this.mood,_this.preview);
}

@override
String toString() {
  final _this = this as MoodInsightEntry;
  return 'MoodInsightEntry(id: ${_this.id}, time: ${_this.time}, mood: ${_this.mood}, preview: ${_this.preview})';
}


}

/// @nodoc
abstract mixin class $MoodInsightEntryCopyWith<$Res>  {
  factory $MoodInsightEntryCopyWith(MoodInsightEntry value, $Res Function(MoodInsightEntry) _then) = _$MoodInsightEntryCopyWithImpl;
@useResult
$Res call({
 String id, DateTime time, DiaryMood? mood, String preview
});




}
/// @nodoc
class _$MoodInsightEntryCopyWithImpl<$Res>
    implements $MoodInsightEntryCopyWith<$Res> {
  _$MoodInsightEntryCopyWithImpl(this._self, this._then);

  final MoodInsightEntry _self;
  final $Res Function(MoodInsightEntry) _then;

/// Create a copy of MoodInsightEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? time = null,Object? mood = freezed,Object? preview = null,}) {
  return _then(MoodInsightEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,time: null == time ? _self.time : time // ignore: cast_nullable_to_non_nullable
as DateTime,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as DiaryMood?,preview: null == preview ? _self.preview : preview // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}



/// @nodoc


class _MoodInsightEntry implements MoodInsightEntry {
  const _MoodInsightEntry({required this.id, required this.time, this.mood, this.preview = ''});
  

@override final  String id;
@override final  DateTime time;
@override final  DiaryMood? mood;
@override@JsonKey() final  String preview;

/// Create a copy of MoodInsightEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MoodInsightEntryCopyWith<_MoodInsightEntry> get copyWith => __$MoodInsightEntryCopyWithImpl<_MoodInsightEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MoodInsightEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.time, time) || other.time == time)&&(identical(other.mood, mood) || other.mood == mood)&&(identical(other.preview, preview) || other.preview == preview));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,time,mood,preview);
}

@override
String toString() {
    return 'MoodInsightEntry(id: $id, time: $time, mood: $mood, preview: $preview)';
}


}

/// @nodoc
abstract mixin class _$MoodInsightEntryCopyWith<$Res> implements $MoodInsightEntryCopyWith<$Res> {
  factory _$MoodInsightEntryCopyWith(_MoodInsightEntry value, $Res Function(_MoodInsightEntry) _then) = __$MoodInsightEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, DateTime time, DiaryMood? mood, String preview
});




}
/// @nodoc
class __$MoodInsightEntryCopyWithImpl<$Res>
    implements _$MoodInsightEntryCopyWith<$Res> {
  __$MoodInsightEntryCopyWithImpl(this._self, this._then);

  final _MoodInsightEntry _self;
  final $Res Function(_MoodInsightEntry) _then;

/// Create a copy of MoodInsightEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? time = null,Object? mood = freezed,Object? preview = null,}) {
  return _then(_MoodInsightEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,time: null == time ? _self.time : time // ignore: cast_nullable_to_non_nullable
as DateTime,mood: freezed == mood ? _self.mood : mood // ignore: cast_nullable_to_non_nullable
as DiaryMood?,preview: null == preview ? _self.preview : preview // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$MoodInsightDay {

 List<MoodInsightEntry> get entries;
/// Create a copy of MoodInsightDay
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoodInsightDayCopyWith<MoodInsightDay> get copyWith => _$MoodInsightDayCopyWithImpl<MoodInsightDay>(this as MoodInsightDay, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MoodInsightDay;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MoodInsightDay&&const DeepCollectionEquality().equals(other.entries, _this.entries));
}


@override
int get hashCode {
  final _this = this as MoodInsightDay;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.entries));
}

@override
String toString() {
  final _this = this as MoodInsightDay;
  return 'MoodInsightDay(entries: ${_this.entries})';
}


}

/// @nodoc
abstract mixin class $MoodInsightDayCopyWith<$Res>  {
  factory $MoodInsightDayCopyWith(MoodInsightDay value, $Res Function(MoodInsightDay) _then) = _$MoodInsightDayCopyWithImpl;
@useResult
$Res call({
 List<MoodInsightEntry> entries
});




}
/// @nodoc
class _$MoodInsightDayCopyWithImpl<$Res>
    implements $MoodInsightDayCopyWith<$Res> {
  _$MoodInsightDayCopyWithImpl(this._self, this._then);

  final MoodInsightDay _self;
  final $Res Function(MoodInsightDay) _then;

/// Create a copy of MoodInsightDay
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? entries = null,}) {
  return _then(MoodInsightDay(
null == entries ? _self.entries : entries // ignore: cast_nullable_to_non_nullable
as List<MoodInsightEntry>,
  ));
}

}



/// @nodoc


class _MoodInsightDay extends MoodInsightDay {
  const _MoodInsightDay( List<MoodInsightEntry> entries): _entries = entries,super._();
  

 final  List<MoodInsightEntry> _entries;
@override List<MoodInsightEntry> get entries {
  if (_entries is EqualUnmodifiableListView) return _entries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_entries);
}


/// Create a copy of MoodInsightDay
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MoodInsightDayCopyWith<_MoodInsightDay> get copyWith => __$MoodInsightDayCopyWithImpl<_MoodInsightDay>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MoodInsightDay&&const DeepCollectionEquality().equals(other.entries, _entries));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_entries));
}

@override
String toString() {
    return 'MoodInsightDay(entries: $entries)';
}


}

/// @nodoc
abstract mixin class _$MoodInsightDayCopyWith<$Res> implements $MoodInsightDayCopyWith<$Res> {
  factory _$MoodInsightDayCopyWith(_MoodInsightDay value, $Res Function(_MoodInsightDay) _then) = __$MoodInsightDayCopyWithImpl;
@override @useResult
$Res call({
 List<MoodInsightEntry> entries
});




}
/// @nodoc
class __$MoodInsightDayCopyWithImpl<$Res>
    implements _$MoodInsightDayCopyWith<$Res> {
  __$MoodInsightDayCopyWithImpl(this._self, this._then);

  final _MoodInsightDay _self;
  final $Res Function(_MoodInsightDay) _then;

/// Create a copy of MoodInsightDay
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? entries = null,}) {
  return _then(_MoodInsightDay(
null == entries ? _self._entries : entries // ignore: cast_nullable_to_non_nullable
as List<MoodInsightEntry>,
  ));
}


}

/// @nodoc
mixin _$MoodInsightsSummary {

 Map<DateTime, MoodInsightDay> get days; double? get average; int get entryCount; int get recordedDays; int get longestGoodStreak; Map<DiaryMood, int> get distribution;
/// Create a copy of MoodInsightsSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoodInsightsSummaryCopyWith<MoodInsightsSummary> get copyWith => _$MoodInsightsSummaryCopyWithImpl<MoodInsightsSummary>(this as MoodInsightsSummary, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MoodInsightsSummary;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MoodInsightsSummary&&const DeepCollectionEquality().equals(other.days, _this.days)&&(identical(other.average, _this.average) || other.average == _this.average)&&(identical(other.entryCount, _this.entryCount) || other.entryCount == _this.entryCount)&&(identical(other.recordedDays, _this.recordedDays) || other.recordedDays == _this.recordedDays)&&(identical(other.longestGoodStreak, _this.longestGoodStreak) || other.longestGoodStreak == _this.longestGoodStreak)&&const DeepCollectionEquality().equals(other.distribution, _this.distribution));
}


@override
int get hashCode {
  final _this = this as MoodInsightsSummary;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.days),_this.average,_this.entryCount,_this.recordedDays,_this.longestGoodStreak,const DeepCollectionEquality().hash(_this.distribution));
}

@override
String toString() {
  final _this = this as MoodInsightsSummary;
  return 'MoodInsightsSummary(days: ${_this.days}, average: ${_this.average}, entryCount: ${_this.entryCount}, recordedDays: ${_this.recordedDays}, longestGoodStreak: ${_this.longestGoodStreak}, distribution: ${_this.distribution})';
}


}

/// @nodoc
abstract mixin class $MoodInsightsSummaryCopyWith<$Res>  {
  factory $MoodInsightsSummaryCopyWith(MoodInsightsSummary value, $Res Function(MoodInsightsSummary) _then) = _$MoodInsightsSummaryCopyWithImpl;
@useResult
$Res call({
 Map<DateTime, MoodInsightDay> days, double? average, int entryCount, int recordedDays, int longestGoodStreak, Map<DiaryMood, int> distribution
});




}
/// @nodoc
class _$MoodInsightsSummaryCopyWithImpl<$Res>
    implements $MoodInsightsSummaryCopyWith<$Res> {
  _$MoodInsightsSummaryCopyWithImpl(this._self, this._then);

  final MoodInsightsSummary _self;
  final $Res Function(MoodInsightsSummary) _then;

/// Create a copy of MoodInsightsSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? days = null,Object? average = freezed,Object? entryCount = null,Object? recordedDays = null,Object? longestGoodStreak = null,Object? distribution = null,}) {
  return _then(MoodInsightsSummary(
days: null == days ? _self.days : days // ignore: cast_nullable_to_non_nullable
as Map<DateTime, MoodInsightDay>,average: freezed == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double?,entryCount: null == entryCount ? _self.entryCount : entryCount // ignore: cast_nullable_to_non_nullable
as int,recordedDays: null == recordedDays ? _self.recordedDays : recordedDays // ignore: cast_nullable_to_non_nullable
as int,longestGoodStreak: null == longestGoodStreak ? _self.longestGoodStreak : longestGoodStreak // ignore: cast_nullable_to_non_nullable
as int,distribution: null == distribution ? _self.distribution : distribution // ignore: cast_nullable_to_non_nullable
as Map<DiaryMood, int>,
  ));
}

}



/// @nodoc


class _MoodInsightsSummary implements MoodInsightsSummary {
  const _MoodInsightsSummary({required  Map<DateTime, MoodInsightDay> days, required this.average, required this.entryCount, required this.recordedDays, required this.longestGoodStreak, required  Map<DiaryMood, int> distribution}): _days = days,_distribution = distribution;
  

 final  Map<DateTime, MoodInsightDay> _days;
@override Map<DateTime, MoodInsightDay> get days {
  if (_days is EqualUnmodifiableMapView) return _days;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_days);
}

@override final  double? average;
@override final  int entryCount;
@override final  int recordedDays;
@override final  int longestGoodStreak;
 final  Map<DiaryMood, int> _distribution;
@override Map<DiaryMood, int> get distribution {
  if (_distribution is EqualUnmodifiableMapView) return _distribution;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_distribution);
}


/// Create a copy of MoodInsightsSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MoodInsightsSummaryCopyWith<_MoodInsightsSummary> get copyWith => __$MoodInsightsSummaryCopyWithImpl<_MoodInsightsSummary>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MoodInsightsSummary&&const DeepCollectionEquality().equals(other.days, _days)&&(identical(other.average, average) || other.average == average)&&(identical(other.entryCount, entryCount) || other.entryCount == entryCount)&&(identical(other.recordedDays, recordedDays) || other.recordedDays == recordedDays)&&(identical(other.longestGoodStreak, longestGoodStreak) || other.longestGoodStreak == longestGoodStreak)&&const DeepCollectionEquality().equals(other.distribution, _distribution));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_days),average,entryCount,recordedDays,longestGoodStreak,const DeepCollectionEquality().hash(_distribution));
}

@override
String toString() {
    return 'MoodInsightsSummary(days: $days, average: $average, entryCount: $entryCount, recordedDays: $recordedDays, longestGoodStreak: $longestGoodStreak, distribution: $distribution)';
}


}

/// @nodoc
abstract mixin class _$MoodInsightsSummaryCopyWith<$Res> implements $MoodInsightsSummaryCopyWith<$Res> {
  factory _$MoodInsightsSummaryCopyWith(_MoodInsightsSummary value, $Res Function(_MoodInsightsSummary) _then) = __$MoodInsightsSummaryCopyWithImpl;
@override @useResult
$Res call({
 Map<DateTime, MoodInsightDay> days, double? average, int entryCount, int recordedDays, int longestGoodStreak, Map<DiaryMood, int> distribution
});




}
/// @nodoc
class __$MoodInsightsSummaryCopyWithImpl<$Res>
    implements _$MoodInsightsSummaryCopyWith<$Res> {
  __$MoodInsightsSummaryCopyWithImpl(this._self, this._then);

  final _MoodInsightsSummary _self;
  final $Res Function(_MoodInsightsSummary) _then;

/// Create a copy of MoodInsightsSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? days = null,Object? average = freezed,Object? entryCount = null,Object? recordedDays = null,Object? longestGoodStreak = null,Object? distribution = null,}) {
  return _then(_MoodInsightsSummary(
days: null == days ? _self._days : days // ignore: cast_nullable_to_non_nullable
as Map<DateTime, MoodInsightDay>,average: freezed == average ? _self.average : average // ignore: cast_nullable_to_non_nullable
as double?,entryCount: null == entryCount ? _self.entryCount : entryCount // ignore: cast_nullable_to_non_nullable
as int,recordedDays: null == recordedDays ? _self.recordedDays : recordedDays // ignore: cast_nullable_to_non_nullable
as int,longestGoodStreak: null == longestGoodStreak ? _self.longestGoodStreak : longestGoodStreak // ignore: cast_nullable_to_non_nullable
as int,distribution: null == distribution ? _self._distribution : distribution // ignore: cast_nullable_to_non_nullable
as Map<DiaryMood, int>,
  ));
}


}

// dart format on
