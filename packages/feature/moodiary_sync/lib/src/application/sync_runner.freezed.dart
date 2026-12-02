// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'sync_runner.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SyncActivity {

 SyncTrigger get trigger; SyncDirection get direction; DateTime get startedAt; String get backendName;
/// Create a copy of SyncActivity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SyncActivityCopyWith<SyncActivity> get copyWith => _$SyncActivityCopyWithImpl<SyncActivity>(this as SyncActivity, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SyncActivity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SyncActivity&&(identical(other.trigger, _this.trigger) || other.trigger == _this.trigger)&&(identical(other.direction, _this.direction) || other.direction == _this.direction)&&(identical(other.startedAt, _this.startedAt) || other.startedAt == _this.startedAt)&&(identical(other.backendName, _this.backendName) || other.backendName == _this.backendName));
}


@override
int get hashCode {
  final _this = this as SyncActivity;
  return Object.hash(runtimeType,_this.trigger,_this.direction,_this.startedAt,_this.backendName);
}

@override
String toString() {
  final _this = this as SyncActivity;
  return 'SyncActivity(trigger: ${_this.trigger}, direction: ${_this.direction}, startedAt: ${_this.startedAt}, backendName: ${_this.backendName})';
}


}

/// @nodoc
abstract mixin class $SyncActivityCopyWith<$Res>  {
  factory $SyncActivityCopyWith(SyncActivity value, $Res Function(SyncActivity) _then) = _$SyncActivityCopyWithImpl;
@useResult
$Res call({
 SyncTrigger trigger, SyncDirection direction, DateTime startedAt, String backendName
});




}
/// @nodoc
class _$SyncActivityCopyWithImpl<$Res>
    implements $SyncActivityCopyWith<$Res> {
  _$SyncActivityCopyWithImpl(this._self, this._then);

  final SyncActivity _self;
  final $Res Function(SyncActivity) _then;

/// Create a copy of SyncActivity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? trigger = null,Object? direction = null,Object? startedAt = null,Object? backendName = null,}) {
  return _then(SyncActivity(
trigger: null == trigger ? _self.trigger : trigger // ignore: cast_nullable_to_non_nullable
as SyncTrigger,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as SyncDirection,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,backendName: null == backendName ? _self.backendName : backendName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}



/// @nodoc


class _SyncActivity implements SyncActivity {
  const _SyncActivity({required this.trigger, required this.direction, required this.startedAt, required this.backendName});
  

@override final  SyncTrigger trigger;
@override final  SyncDirection direction;
@override final  DateTime startedAt;
@override final  String backendName;

/// Create a copy of SyncActivity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SyncActivityCopyWith<_SyncActivity> get copyWith => __$SyncActivityCopyWithImpl<_SyncActivity>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SyncActivity&&(identical(other.trigger, trigger) || other.trigger == trigger)&&(identical(other.direction, direction) || other.direction == direction)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.backendName, backendName) || other.backendName == backendName));
}


@override
int get hashCode {
    return Object.hash(runtimeType,trigger,direction,startedAt,backendName);
}

@override
String toString() {
    return 'SyncActivity(trigger: $trigger, direction: $direction, startedAt: $startedAt, backendName: $backendName)';
}


}

/// @nodoc
abstract mixin class _$SyncActivityCopyWith<$Res> implements $SyncActivityCopyWith<$Res> {
  factory _$SyncActivityCopyWith(_SyncActivity value, $Res Function(_SyncActivity) _then) = __$SyncActivityCopyWithImpl;
@override @useResult
$Res call({
 SyncTrigger trigger, SyncDirection direction, DateTime startedAt, String backendName
});




}
/// @nodoc
class __$SyncActivityCopyWithImpl<$Res>
    implements _$SyncActivityCopyWith<$Res> {
  __$SyncActivityCopyWithImpl(this._self, this._then);

  final _SyncActivity _self;
  final $Res Function(_SyncActivity) _then;

/// Create a copy of SyncActivity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? trigger = null,Object? direction = null,Object? startedAt = null,Object? backendName = null,}) {
  return _then(_SyncActivity(
trigger: null == trigger ? _self.trigger : trigger // ignore: cast_nullable_to_non_nullable
as SyncTrigger,direction: null == direction ? _self.direction : direction // ignore: cast_nullable_to_non_nullable
as SyncDirection,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,backendName: null == backendName ? _self.backendName : backendName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$SyncStatus {

 SyncActivity? get running; bool get stopping; SyncOutcome? get last; SyncHealth get health; DateTime? get healthSince; String? get healthDetail;
/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SyncStatusCopyWith<SyncStatus> get copyWith => _$SyncStatusCopyWithImpl<SyncStatus>(this as SyncStatus, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SyncStatus;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SyncStatus&&(identical(other.running, _this.running) || other.running == _this.running)&&(identical(other.stopping, _this.stopping) || other.stopping == _this.stopping)&&(identical(other.last, _this.last) || other.last == _this.last)&&(identical(other.health, _this.health) || other.health == _this.health)&&(identical(other.healthSince, _this.healthSince) || other.healthSince == _this.healthSince)&&(identical(other.healthDetail, _this.healthDetail) || other.healthDetail == _this.healthDetail));
}


@override
int get hashCode {
  final _this = this as SyncStatus;
  return Object.hash(runtimeType,_this.running,_this.stopping,_this.last,_this.health,_this.healthSince,_this.healthDetail);
}

@override
String toString() {
  final _this = this as SyncStatus;
  return 'SyncStatus(running: ${_this.running}, stopping: ${_this.stopping}, last: ${_this.last}, health: ${_this.health}, healthSince: ${_this.healthSince}, healthDetail: ${_this.healthDetail})';
}


}

/// @nodoc
abstract mixin class $SyncStatusCopyWith<$Res>  {
  factory $SyncStatusCopyWith(SyncStatus value, $Res Function(SyncStatus) _then) = _$SyncStatusCopyWithImpl;
@useResult
$Res call({
 SyncActivity? running, bool stopping, SyncOutcome? last, SyncHealth health, DateTime? healthSince, String? healthDetail
});


$SyncActivityCopyWith<$Res>? get running;

}
/// @nodoc
class _$SyncStatusCopyWithImpl<$Res>
    implements $SyncStatusCopyWith<$Res> {
  _$SyncStatusCopyWithImpl(this._self, this._then);

  final SyncStatus _self;
  final $Res Function(SyncStatus) _then;

/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? running = freezed,Object? stopping = null,Object? last = freezed,Object? health = null,Object? healthSince = freezed,Object? healthDetail = freezed,}) {
  return _then(SyncStatus(
running: freezed == running ? _self.running : running // ignore: cast_nullable_to_non_nullable
as SyncActivity?,stopping: null == stopping ? _self.stopping : stopping // ignore: cast_nullable_to_non_nullable
as bool,last: freezed == last ? _self.last : last // ignore: cast_nullable_to_non_nullable
as SyncOutcome?,health: null == health ? _self.health : health // ignore: cast_nullable_to_non_nullable
as SyncHealth,healthSince: freezed == healthSince ? _self.healthSince : healthSince // ignore: cast_nullable_to_non_nullable
as DateTime?,healthDetail: freezed == healthDetail ? _self.healthDetail : healthDetail // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SyncActivityCopyWith<$Res>? get running {
    if (_self.running == null) {
    return null;
  }

  return $SyncActivityCopyWith<$Res>(_self.running!, (value) {
    return _then(_self.copyWith(running: value));
  });
}
}



/// @nodoc


class _SyncStatus extends SyncStatus {
  const _SyncStatus({this.running, this.stopping = false, this.last, this.health = SyncHealth.unknown, this.healthSince, this.healthDetail}): super._();
  

@override final  SyncActivity? running;
@override@JsonKey() final  bool stopping;
@override final  SyncOutcome? last;
@override@JsonKey() final  SyncHealth health;
@override final  DateTime? healthSince;
@override final  String? healthDetail;

/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SyncStatusCopyWith<_SyncStatus> get copyWith => __$SyncStatusCopyWithImpl<_SyncStatus>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SyncStatus&&(identical(other.running, running) || other.running == running)&&(identical(other.stopping, stopping) || other.stopping == stopping)&&(identical(other.last, last) || other.last == last)&&(identical(other.health, health) || other.health == health)&&(identical(other.healthSince, healthSince) || other.healthSince == healthSince)&&(identical(other.healthDetail, healthDetail) || other.healthDetail == healthDetail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,running,stopping,last,health,healthSince,healthDetail);
}

@override
String toString() {
    return 'SyncStatus(running: $running, stopping: $stopping, last: $last, health: $health, healthSince: $healthSince, healthDetail: $healthDetail)';
}


}

/// @nodoc
abstract mixin class _$SyncStatusCopyWith<$Res> implements $SyncStatusCopyWith<$Res> {
  factory _$SyncStatusCopyWith(_SyncStatus value, $Res Function(_SyncStatus) _then) = __$SyncStatusCopyWithImpl;
@override @useResult
$Res call({
 SyncActivity? running, bool stopping, SyncOutcome? last, SyncHealth health, DateTime? healthSince, String? healthDetail
});


@override $SyncActivityCopyWith<$Res>? get running;

}
/// @nodoc
class __$SyncStatusCopyWithImpl<$Res>
    implements _$SyncStatusCopyWith<$Res> {
  __$SyncStatusCopyWithImpl(this._self, this._then);

  final _SyncStatus _self;
  final $Res Function(_SyncStatus) _then;

/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? running = freezed,Object? stopping = null,Object? last = freezed,Object? health = null,Object? healthSince = freezed,Object? healthDetail = freezed,}) {
  return _then(_SyncStatus(
running: freezed == running ? _self.running : running // ignore: cast_nullable_to_non_nullable
as SyncActivity?,stopping: null == stopping ? _self.stopping : stopping // ignore: cast_nullable_to_non_nullable
as bool,last: freezed == last ? _self.last : last // ignore: cast_nullable_to_non_nullable
as SyncOutcome?,health: null == health ? _self.health : health // ignore: cast_nullable_to_non_nullable
as SyncHealth,healthSince: freezed == healthSince ? _self.healthSince : healthSince // ignore: cast_nullable_to_non_nullable
as DateTime?,healthDetail: freezed == healthDetail ? _self.healthDetail : healthDetail // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of SyncStatus
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SyncActivityCopyWith<$Res>? get running {
    if (_self.running == null) {
    return null;
  }

  return $SyncActivityCopyWith<$Res>(_self.running!, (value) {
    return _then(_self.copyWith(running: value));
  });
}
}

// dart format on
