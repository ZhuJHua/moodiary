// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'storage_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StorageDisplay {

/// What the page draws: the latest finished report, or the partial one on
/// first open, before any scan has finished.
 StorageReport? get report; bool get scanning; Object? get error;
/// Create a copy of StorageDisplay
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StorageDisplayCopyWith<StorageDisplay> get copyWith => _$StorageDisplayCopyWithImpl<StorageDisplay>(this as StorageDisplay, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StorageDisplay;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageDisplay&&(identical(other.report, _this.report) || other.report == _this.report)&&(identical(other.scanning, _this.scanning) || other.scanning == _this.scanning)&&const DeepCollectionEquality().equals(other.error, _this.error));
}


@override
int get hashCode {
  final _this = this as StorageDisplay;
  return Object.hash(runtimeType,_this.report,_this.scanning,const DeepCollectionEquality().hash(_this.error));
}

@override
String toString() {
  final _this = this as StorageDisplay;
  return 'StorageDisplay(report: ${_this.report}, scanning: ${_this.scanning}, error: ${_this.error})';
}


}

/// @nodoc
abstract mixin class $StorageDisplayCopyWith<$Res>  {
  factory $StorageDisplayCopyWith(StorageDisplay value, $Res Function(StorageDisplay) _then) = _$StorageDisplayCopyWithImpl;
@useResult
$Res call({
 StorageReport? report, bool scanning, Object? error
});




}
/// @nodoc
class _$StorageDisplayCopyWithImpl<$Res>
    implements $StorageDisplayCopyWith<$Res> {
  _$StorageDisplayCopyWithImpl(this._self, this._then);

  final StorageDisplay _self;
  final $Res Function(StorageDisplay) _then;

/// Create a copy of StorageDisplay
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? report = freezed,Object? scanning = null,Object? error = freezed,}) {
  return _then(StorageDisplay(
report: freezed == report ? _self.report : report // ignore: cast_nullable_to_non_nullable
as StorageReport?,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,
  ));
}

}



/// @nodoc


class _StorageDisplay extends StorageDisplay {
  const _StorageDisplay({this.report, this.scanning = true, this.error}): super._();
  

/// What the page draws: the latest finished report, or the partial one on
/// first open, before any scan has finished.
@override final  StorageReport? report;
@override@JsonKey() final  bool scanning;
@override final  Object? error;

/// Create a copy of StorageDisplay
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StorageDisplayCopyWith<_StorageDisplay> get copyWith => __$StorageDisplayCopyWithImpl<_StorageDisplay>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StorageDisplay&&(identical(other.report, report) || other.report == report)&&(identical(other.scanning, scanning) || other.scanning == scanning)&&const DeepCollectionEquality().equals(other.error, error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,report,scanning,const DeepCollectionEquality().hash(error));
}

@override
String toString() {
    return 'StorageDisplay(report: $report, scanning: $scanning, error: $error)';
}


}

/// @nodoc
abstract mixin class _$StorageDisplayCopyWith<$Res> implements $StorageDisplayCopyWith<$Res> {
  factory _$StorageDisplayCopyWith(_StorageDisplay value, $Res Function(_StorageDisplay) _then) = __$StorageDisplayCopyWithImpl;
@override @useResult
$Res call({
 StorageReport? report, bool scanning, Object? error
});




}
/// @nodoc
class __$StorageDisplayCopyWithImpl<$Res>
    implements _$StorageDisplayCopyWith<$Res> {
  __$StorageDisplayCopyWithImpl(this._self, this._then);

  final _StorageDisplay _self;
  final $Res Function(_StorageDisplay) _then;

/// Create a copy of StorageDisplay
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? report = freezed,Object? scanning = null,Object? error = freezed,}) {
  return _then(_StorageDisplay(
report: freezed == report ? _self.report : report // ignore: cast_nullable_to_non_nullable
as StorageReport?,scanning: null == scanning ? _self.scanning : scanning // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error ,
  ));
}


}

/// @nodoc
mixin _$StorageSelectionState {

 Set<StorageCleanupKind> get checked; bool get cleaning;
/// Create a copy of StorageSelectionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StorageSelectionStateCopyWith<StorageSelectionState> get copyWith => _$StorageSelectionStateCopyWithImpl<StorageSelectionState>(this as StorageSelectionState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StorageSelectionState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StorageSelectionState&&const DeepCollectionEquality().equals(other.checked, _this.checked)&&(identical(other.cleaning, _this.cleaning) || other.cleaning == _this.cleaning));
}


@override
int get hashCode {
  final _this = this as StorageSelectionState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.checked),_this.cleaning);
}

@override
String toString() {
  final _this = this as StorageSelectionState;
  return 'StorageSelectionState(checked: ${_this.checked}, cleaning: ${_this.cleaning})';
}


}

/// @nodoc
abstract mixin class $StorageSelectionStateCopyWith<$Res>  {
  factory $StorageSelectionStateCopyWith(StorageSelectionState value, $Res Function(StorageSelectionState) _then) = _$StorageSelectionStateCopyWithImpl;
@useResult
$Res call({
 Set<StorageCleanupKind> checked, bool cleaning
});




}
/// @nodoc
class _$StorageSelectionStateCopyWithImpl<$Res>
    implements $StorageSelectionStateCopyWith<$Res> {
  _$StorageSelectionStateCopyWithImpl(this._self, this._then);

  final StorageSelectionState _self;
  final $Res Function(StorageSelectionState) _then;

/// Create a copy of StorageSelectionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? checked = null,Object? cleaning = null,}) {
  return _then(StorageSelectionState(
checked: null == checked ? _self.checked : checked // ignore: cast_nullable_to_non_nullable
as Set<StorageCleanupKind>,cleaning: null == cleaning ? _self.cleaning : cleaning // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}



/// @nodoc


class _StorageSelectionState extends StorageSelectionState {
  const _StorageSelectionState({ Set<StorageCleanupKind> checked = const {StorageCleanupKind.retiredModel, StorageCleanupKind.unusedModel, StorageCleanupKind.partialDownload, StorageCleanupKind.cache}, this.cleaning = false}): _checked = checked,super._();
  

 final  Set<StorageCleanupKind> _checked;
@override@JsonKey() Set<StorageCleanupKind> get checked {
  if (_checked is EqualUnmodifiableSetView) return _checked;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_checked);
}

@override@JsonKey() final  bool cleaning;

/// Create a copy of StorageSelectionState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StorageSelectionStateCopyWith<_StorageSelectionState> get copyWith => __$StorageSelectionStateCopyWithImpl<_StorageSelectionState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StorageSelectionState&&const DeepCollectionEquality().equals(other.checked, _checked)&&(identical(other.cleaning, cleaning) || other.cleaning == cleaning));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_checked),cleaning);
}

@override
String toString() {
    return 'StorageSelectionState(checked: $checked, cleaning: $cleaning)';
}


}

/// @nodoc
abstract mixin class _$StorageSelectionStateCopyWith<$Res> implements $StorageSelectionStateCopyWith<$Res> {
  factory _$StorageSelectionStateCopyWith(_StorageSelectionState value, $Res Function(_StorageSelectionState) _then) = __$StorageSelectionStateCopyWithImpl;
@override @useResult
$Res call({
 Set<StorageCleanupKind> checked, bool cleaning
});




}
/// @nodoc
class __$StorageSelectionStateCopyWithImpl<$Res>
    implements _$StorageSelectionStateCopyWith<$Res> {
  __$StorageSelectionStateCopyWithImpl(this._self, this._then);

  final _StorageSelectionState _self;
  final $Res Function(_StorageSelectionState) _then;

/// Create a copy of StorageSelectionState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? checked = null,Object? cleaning = null,}) {
  return _then(_StorageSelectionState(
checked: null == checked ? _self._checked : checked // ignore: cast_nullable_to_non_nullable
as Set<StorageCleanupKind>,cleaning: null == cleaning ? _self.cleaning : cleaning // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
