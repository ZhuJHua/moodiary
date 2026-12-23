// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mood_insights_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MoodInsightsCardData {

 MoodInsightsSummary get month; double? get delta; List<MoodInsightDay?> get lastSevenDays; bool get hasRecordedMood; DateTime get today;
/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoodInsightsCardDataCopyWith<MoodInsightsCardData> get copyWith => _$MoodInsightsCardDataCopyWithImpl<MoodInsightsCardData>(this as MoodInsightsCardData, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MoodInsightsCardData;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MoodInsightsCardData&&(identical(other.month, _this.month) || other.month == _this.month)&&(identical(other.delta, _this.delta) || other.delta == _this.delta)&&const DeepCollectionEquality().equals(other.lastSevenDays, _this.lastSevenDays)&&(identical(other.hasRecordedMood, _this.hasRecordedMood) || other.hasRecordedMood == _this.hasRecordedMood)&&(identical(other.today, _this.today) || other.today == _this.today));
}


@override
int get hashCode {
  final _this = this as MoodInsightsCardData;
  return Object.hash(runtimeType,_this.month,_this.delta,const DeepCollectionEquality().hash(_this.lastSevenDays),_this.hasRecordedMood,_this.today);
}

@override
String toString() {
  final _this = this as MoodInsightsCardData;
  return 'MoodInsightsCardData(month: ${_this.month}, delta: ${_this.delta}, lastSevenDays: ${_this.lastSevenDays}, hasRecordedMood: ${_this.hasRecordedMood}, today: ${_this.today})';
}


}

/// @nodoc
abstract mixin class $MoodInsightsCardDataCopyWith<$Res>  {
  factory $MoodInsightsCardDataCopyWith(MoodInsightsCardData value, $Res Function(MoodInsightsCardData) _then) = _$MoodInsightsCardDataCopyWithImpl;
@useResult
$Res call({
 MoodInsightsSummary month, double? delta, List<MoodInsightDay?> lastSevenDays, bool hasRecordedMood, DateTime today
});


$MoodInsightsSummaryCopyWith<$Res> get month;

}
/// @nodoc
class _$MoodInsightsCardDataCopyWithImpl<$Res>
    implements $MoodInsightsCardDataCopyWith<$Res> {
  _$MoodInsightsCardDataCopyWithImpl(this._self, this._then);

  final MoodInsightsCardData _self;
  final $Res Function(MoodInsightsCardData) _then;

/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? month = null,Object? delta = freezed,Object? lastSevenDays = null,Object? hasRecordedMood = null,Object? today = null,}) {
  return _then(MoodInsightsCardData(
month: null == month ? _self.month : month // ignore: cast_nullable_to_non_nullable
as MoodInsightsSummary,delta: freezed == delta ? _self.delta : delta // ignore: cast_nullable_to_non_nullable
as double?,lastSevenDays: null == lastSevenDays ? _self.lastSevenDays : lastSevenDays // ignore: cast_nullable_to_non_nullable
as List<MoodInsightDay?>,hasRecordedMood: null == hasRecordedMood ? _self.hasRecordedMood : hasRecordedMood // ignore: cast_nullable_to_non_nullable
as bool,today: null == today ? _self.today : today // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}
/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoodInsightsSummaryCopyWith<$Res> get month {

  return $MoodInsightsSummaryCopyWith<$Res>(_self.month, (value) {
    return _then(_self.copyWith(month: value));
  });
}
}



/// @nodoc


class _MoodInsightsCardData implements MoodInsightsCardData {
  const _MoodInsightsCardData({required this.month, required this.delta, required  List<MoodInsightDay?> lastSevenDays, required this.hasRecordedMood, required this.today}): _lastSevenDays = lastSevenDays;
  

@override final  MoodInsightsSummary month;
@override final  double? delta;
 final  List<MoodInsightDay?> _lastSevenDays;
@override List<MoodInsightDay?> get lastSevenDays {
  if (_lastSevenDays is EqualUnmodifiableListView) return _lastSevenDays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_lastSevenDays);
}

@override final  bool hasRecordedMood;
@override final  DateTime today;

/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MoodInsightsCardDataCopyWith<_MoodInsightsCardData> get copyWith => __$MoodInsightsCardDataCopyWithImpl<_MoodInsightsCardData>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MoodInsightsCardData&&(identical(other.month, month) || other.month == month)&&(identical(other.delta, delta) || other.delta == delta)&&const DeepCollectionEquality().equals(other.lastSevenDays, _lastSevenDays)&&(identical(other.hasRecordedMood, hasRecordedMood) || other.hasRecordedMood == hasRecordedMood)&&(identical(other.today, today) || other.today == today));
}


@override
int get hashCode {
    return Object.hash(runtimeType,month,delta,const DeepCollectionEquality().hash(_lastSevenDays),hasRecordedMood,today);
}

@override
String toString() {
    return 'MoodInsightsCardData(month: $month, delta: $delta, lastSevenDays: $lastSevenDays, hasRecordedMood: $hasRecordedMood, today: $today)';
}


}

/// @nodoc
abstract mixin class _$MoodInsightsCardDataCopyWith<$Res> implements $MoodInsightsCardDataCopyWith<$Res> {
  factory _$MoodInsightsCardDataCopyWith(_MoodInsightsCardData value, $Res Function(_MoodInsightsCardData) _then) = __$MoodInsightsCardDataCopyWithImpl;
@override @useResult
$Res call({
 MoodInsightsSummary month, double? delta, List<MoodInsightDay?> lastSevenDays, bool hasRecordedMood, DateTime today
});


@override $MoodInsightsSummaryCopyWith<$Res> get month;

}
/// @nodoc
class __$MoodInsightsCardDataCopyWithImpl<$Res>
    implements _$MoodInsightsCardDataCopyWith<$Res> {
  __$MoodInsightsCardDataCopyWithImpl(this._self, this._then);

  final _MoodInsightsCardData _self;
  final $Res Function(_MoodInsightsCardData) _then;

/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? month = null,Object? delta = freezed,Object? lastSevenDays = null,Object? hasRecordedMood = null,Object? today = null,}) {
  return _then(_MoodInsightsCardData(
month: null == month ? _self.month : month // ignore: cast_nullable_to_non_nullable
as MoodInsightsSummary,delta: freezed == delta ? _self.delta : delta // ignore: cast_nullable_to_non_nullable
as double?,lastSevenDays: null == lastSevenDays ? _self._lastSevenDays : lastSevenDays // ignore: cast_nullable_to_non_nullable
as List<MoodInsightDay?>,hasRecordedMood: null == hasRecordedMood ? _self.hasRecordedMood : hasRecordedMood // ignore: cast_nullable_to_non_nullable
as bool,today: null == today ? _self.today : today // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

/// Create a copy of MoodInsightsCardData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MoodInsightsSummaryCopyWith<$Res> get month {

  return $MoodInsightsSummaryCopyWith<$Res>(_self.month, (value) {
    return _then(_self.copyWith(month: value));
  });
}
}

// dart format on
