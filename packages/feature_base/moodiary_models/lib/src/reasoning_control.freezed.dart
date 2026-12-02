// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'reasoning_control.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ReasoningControl {

 ReasoningControlType get type; List<String> get values; int? get min; int? get max;
/// Create a copy of ReasoningControl
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReasoningControlCopyWith<ReasoningControl> get copyWith => _$ReasoningControlCopyWithImpl<ReasoningControl>(this as ReasoningControl, _$identity);

  /// Serializes this ReasoningControl to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ReasoningControl;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReasoningControl&&(identical(other.type, _this.type) || other.type == _this.type)&&const DeepCollectionEquality().equals(other.values, _this.values)&&(identical(other.min, _this.min) || other.min == _this.min)&&(identical(other.max, _this.max) || other.max == _this.max));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ReasoningControl;
  return Object.hash(runtimeType,_this.type,const DeepCollectionEquality().hash(_this.values),_this.min,_this.max);
}

@override
String toString() {
  final _this = this as ReasoningControl;
  return 'ReasoningControl(type: ${_this.type}, values: ${_this.values}, min: ${_this.min}, max: ${_this.max})';
}


}

/// @nodoc
abstract mixin class $ReasoningControlCopyWith<$Res>  {
  factory $ReasoningControlCopyWith(ReasoningControl value, $Res Function(ReasoningControl) _then) = _$ReasoningControlCopyWithImpl;
@useResult
$Res call({
 ReasoningControlType type, List<String> values, int? min, int? max
});




}
/// @nodoc
class _$ReasoningControlCopyWithImpl<$Res>
    implements $ReasoningControlCopyWith<$Res> {
  _$ReasoningControlCopyWithImpl(this._self, this._then);

  final ReasoningControl _self;
  final $Res Function(ReasoningControl) _then;

/// Create a copy of ReasoningControl
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? values = null,Object? min = freezed,Object? max = freezed,}) {
  return _then(ReasoningControl(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ReasoningControlType,values: null == values ? _self.values : values // ignore: cast_nullable_to_non_nullable
as List<String>,min: freezed == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as int?,max: freezed == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}



/// @nodoc
@JsonSerializable()

class _ReasoningControl extends ReasoningControl {
  const _ReasoningControl({required this.type,  List<String> values = const <String>[], this.min, this.max}): _values = values,super._();
  factory _ReasoningControl.fromJson(Map<String, dynamic> json) => _$ReasoningControlFromJson(json);

@override final  ReasoningControlType type;
 final  List<String> _values;
@override@JsonKey() List<String> get values {
  if (_values is EqualUnmodifiableListView) return _values;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_values);
}

@override final  int? min;
@override final  int? max;

/// Create a copy of ReasoningControl
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReasoningControlCopyWith<_ReasoningControl> get copyWith => __$ReasoningControlCopyWithImpl<_ReasoningControl>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReasoningControlToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReasoningControl&&(identical(other.type, type) || other.type == type)&&const DeepCollectionEquality().equals(other.values, _values)&&(identical(other.min, min) || other.min == min)&&(identical(other.max, max) || other.max == max));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,type,const DeepCollectionEquality().hash(_values),min,max);
}

@override
String toString() {
    return 'ReasoningControl(type: $type, values: $values, min: $min, max: $max)';
}


}

/// @nodoc
abstract mixin class _$ReasoningControlCopyWith<$Res> implements $ReasoningControlCopyWith<$Res> {
  factory _$ReasoningControlCopyWith(_ReasoningControl value, $Res Function(_ReasoningControl) _then) = __$ReasoningControlCopyWithImpl;
@override @useResult
$Res call({
 ReasoningControlType type, List<String> values, int? min, int? max
});




}
/// @nodoc
class __$ReasoningControlCopyWithImpl<$Res>
    implements _$ReasoningControlCopyWith<$Res> {
  __$ReasoningControlCopyWithImpl(this._self, this._then);

  final _ReasoningControl _self;
  final $Res Function(_ReasoningControl) _then;

/// Create a copy of ReasoningControl
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? values = null,Object? min = freezed,Object? max = freezed,}) {
  return _then(_ReasoningControl(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ReasoningControlType,values: null == values ? _self._values : values // ignore: cast_nullable_to_non_nullable
as List<String>,min: freezed == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as int?,max: freezed == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
