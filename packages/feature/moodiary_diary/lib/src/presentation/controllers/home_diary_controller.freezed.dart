// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'home_diary_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$HomeDiaryListState {

 List<DiarySummary> get items; DiarySort get sort; bool get hasMoreBefore; bool get hasMoreAfter; bool get isLoadingBefore; bool get isLoadingAfter; Object? get loadBeforeError; Object? get loadAfterError; int get windowVersion;
/// Create a copy of HomeDiaryListState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HomeDiaryListStateCopyWith<HomeDiaryListState> get copyWith => _$HomeDiaryListStateCopyWithImpl<HomeDiaryListState>(this as HomeDiaryListState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as HomeDiaryListState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HomeDiaryListState&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.sort, _this.sort) || other.sort == _this.sort)&&(identical(other.hasMoreBefore, _this.hasMoreBefore) || other.hasMoreBefore == _this.hasMoreBefore)&&(identical(other.hasMoreAfter, _this.hasMoreAfter) || other.hasMoreAfter == _this.hasMoreAfter)&&(identical(other.isLoadingBefore, _this.isLoadingBefore) || other.isLoadingBefore == _this.isLoadingBefore)&&(identical(other.isLoadingAfter, _this.isLoadingAfter) || other.isLoadingAfter == _this.isLoadingAfter)&&const DeepCollectionEquality().equals(other.loadBeforeError, _this.loadBeforeError)&&const DeepCollectionEquality().equals(other.loadAfterError, _this.loadAfterError)&&(identical(other.windowVersion, _this.windowVersion) || other.windowVersion == _this.windowVersion));
}


@override
int get hashCode {
  final _this = this as HomeDiaryListState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.items),_this.sort,_this.hasMoreBefore,_this.hasMoreAfter,_this.isLoadingBefore,_this.isLoadingAfter,const DeepCollectionEquality().hash(_this.loadBeforeError),const DeepCollectionEquality().hash(_this.loadAfterError),_this.windowVersion);
}

@override
String toString() {
  final _this = this as HomeDiaryListState;
  return 'HomeDiaryListState(items: ${_this.items}, sort: ${_this.sort}, hasMoreBefore: ${_this.hasMoreBefore}, hasMoreAfter: ${_this.hasMoreAfter}, isLoadingBefore: ${_this.isLoadingBefore}, isLoadingAfter: ${_this.isLoadingAfter}, loadBeforeError: ${_this.loadBeforeError}, loadAfterError: ${_this.loadAfterError}, windowVersion: ${_this.windowVersion})';
}


}

/// @nodoc
abstract mixin class $HomeDiaryListStateCopyWith<$Res>  {
  factory $HomeDiaryListStateCopyWith(HomeDiaryListState value, $Res Function(HomeDiaryListState) _then) = _$HomeDiaryListStateCopyWithImpl;
@useResult
$Res call({
 List<DiarySummary> items, DiarySort sort, bool hasMoreBefore, bool hasMoreAfter, bool isLoadingBefore, bool isLoadingAfter, Object? loadBeforeError, Object? loadAfterError, int windowVersion
});




}
/// @nodoc
class _$HomeDiaryListStateCopyWithImpl<$Res>
    implements $HomeDiaryListStateCopyWith<$Res> {
  _$HomeDiaryListStateCopyWithImpl(this._self, this._then);

  final HomeDiaryListState _self;
  final $Res Function(HomeDiaryListState) _then;

/// Create a copy of HomeDiaryListState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? sort = null,Object? hasMoreBefore = null,Object? hasMoreAfter = null,Object? isLoadingBefore = null,Object? isLoadingAfter = null,Object? loadBeforeError = freezed,Object? loadAfterError = freezed,Object? windowVersion = null,}) {
  return _then(HomeDiaryListState(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<DiarySummary>,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as DiarySort,hasMoreBefore: null == hasMoreBefore ? _self.hasMoreBefore : hasMoreBefore // ignore: cast_nullable_to_non_nullable
as bool,hasMoreAfter: null == hasMoreAfter ? _self.hasMoreAfter : hasMoreAfter // ignore: cast_nullable_to_non_nullable
as bool,isLoadingBefore: null == isLoadingBefore ? _self.isLoadingBefore : isLoadingBefore // ignore: cast_nullable_to_non_nullable
as bool,isLoadingAfter: null == isLoadingAfter ? _self.isLoadingAfter : isLoadingAfter // ignore: cast_nullable_to_non_nullable
as bool,loadBeforeError: freezed == loadBeforeError ? _self.loadBeforeError : loadBeforeError ,loadAfterError: freezed == loadAfterError ? _self.loadAfterError : loadAfterError ,windowVersion: null == windowVersion ? _self.windowVersion : windowVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}



/// @nodoc


class _HomeDiaryListState implements HomeDiaryListState {
  const _HomeDiaryListState({required  List<DiarySummary> items, required this.sort, required this.hasMoreBefore, required this.hasMoreAfter, this.isLoadingBefore = false, this.isLoadingAfter = false, this.loadBeforeError, this.loadAfterError, required this.windowVersion}): _items = items;
  

 final  List<DiarySummary> _items;
@override List<DiarySummary> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override final  DiarySort sort;
@override final  bool hasMoreBefore;
@override final  bool hasMoreAfter;
@override@JsonKey() final  bool isLoadingBefore;
@override@JsonKey() final  bool isLoadingAfter;
@override final  Object? loadBeforeError;
@override final  Object? loadAfterError;
@override final  int windowVersion;

/// Create a copy of HomeDiaryListState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HomeDiaryListStateCopyWith<_HomeDiaryListState> get copyWith => __$HomeDiaryListStateCopyWithImpl<_HomeDiaryListState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HomeDiaryListState&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.hasMoreBefore, hasMoreBefore) || other.hasMoreBefore == hasMoreBefore)&&(identical(other.hasMoreAfter, hasMoreAfter) || other.hasMoreAfter == hasMoreAfter)&&(identical(other.isLoadingBefore, isLoadingBefore) || other.isLoadingBefore == isLoadingBefore)&&(identical(other.isLoadingAfter, isLoadingAfter) || other.isLoadingAfter == isLoadingAfter)&&const DeepCollectionEquality().equals(other.loadBeforeError, loadBeforeError)&&const DeepCollectionEquality().equals(other.loadAfterError, loadAfterError)&&(identical(other.windowVersion, windowVersion) || other.windowVersion == windowVersion));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),sort,hasMoreBefore,hasMoreAfter,isLoadingBefore,isLoadingAfter,const DeepCollectionEquality().hash(loadBeforeError),const DeepCollectionEquality().hash(loadAfterError),windowVersion);
}

@override
String toString() {
    return 'HomeDiaryListState(items: $items, sort: $sort, hasMoreBefore: $hasMoreBefore, hasMoreAfter: $hasMoreAfter, isLoadingBefore: $isLoadingBefore, isLoadingAfter: $isLoadingAfter, loadBeforeError: $loadBeforeError, loadAfterError: $loadAfterError, windowVersion: $windowVersion)';
}


}

/// @nodoc
abstract mixin class _$HomeDiaryListStateCopyWith<$Res> implements $HomeDiaryListStateCopyWith<$Res> {
  factory _$HomeDiaryListStateCopyWith(_HomeDiaryListState value, $Res Function(_HomeDiaryListState) _then) = __$HomeDiaryListStateCopyWithImpl;
@override @useResult
$Res call({
 List<DiarySummary> items, DiarySort sort, bool hasMoreBefore, bool hasMoreAfter, bool isLoadingBefore, bool isLoadingAfter, Object? loadBeforeError, Object? loadAfterError, int windowVersion
});




}
/// @nodoc
class __$HomeDiaryListStateCopyWithImpl<$Res>
    implements _$HomeDiaryListStateCopyWith<$Res> {
  __$HomeDiaryListStateCopyWithImpl(this._self, this._then);

  final _HomeDiaryListState _self;
  final $Res Function(_HomeDiaryListState) _then;

/// Create a copy of HomeDiaryListState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? sort = null,Object? hasMoreBefore = null,Object? hasMoreAfter = null,Object? isLoadingBefore = null,Object? isLoadingAfter = null,Object? loadBeforeError = freezed,Object? loadAfterError = freezed,Object? windowVersion = null,}) {
  return _then(_HomeDiaryListState(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<DiarySummary>,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as DiarySort,hasMoreBefore: null == hasMoreBefore ? _self.hasMoreBefore : hasMoreBefore // ignore: cast_nullable_to_non_nullable
as bool,hasMoreAfter: null == hasMoreAfter ? _self.hasMoreAfter : hasMoreAfter // ignore: cast_nullable_to_non_nullable
as bool,isLoadingBefore: null == isLoadingBefore ? _self.isLoadingBefore : isLoadingBefore // ignore: cast_nullable_to_non_nullable
as bool,isLoadingAfter: null == isLoadingAfter ? _self.isLoadingAfter : isLoadingAfter // ignore: cast_nullable_to_non_nullable
as bool,loadBeforeError: freezed == loadBeforeError ? _self.loadBeforeError : loadBeforeError ,loadAfterError: freezed == loadAfterError ? _self.loadAfterError : loadAfterError ,windowVersion: null == windowVersion ? _self.windowVersion : windowVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
