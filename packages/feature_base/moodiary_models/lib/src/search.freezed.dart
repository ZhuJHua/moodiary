// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'search.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DiarySearchHit {

 Diary get diary; String get excerpt; bool get keyword; double? get similarity;
/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiarySearchHitCopyWith<DiarySearchHit> get copyWith => _$DiarySearchHitCopyWithImpl<DiarySearchHit>(this as DiarySearchHit, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DiarySearchHit;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiarySearchHit&&(identical(other.diary, _this.diary) || other.diary == _this.diary)&&(identical(other.excerpt, _this.excerpt) || other.excerpt == _this.excerpt)&&(identical(other.keyword, _this.keyword) || other.keyword == _this.keyword)&&(identical(other.similarity, _this.similarity) || other.similarity == _this.similarity));
}


@override
int get hashCode {
  final _this = this as DiarySearchHit;
  return Object.hash(runtimeType,_this.diary,_this.excerpt,_this.keyword,_this.similarity);
}

@override
String toString() {
  final _this = this as DiarySearchHit;
  return 'DiarySearchHit(diary: ${_this.diary}, excerpt: ${_this.excerpt}, keyword: ${_this.keyword}, similarity: ${_this.similarity})';
}


}

/// @nodoc
abstract mixin class $DiarySearchHitCopyWith<$Res>  {
  factory $DiarySearchHitCopyWith(DiarySearchHit value, $Res Function(DiarySearchHit) _then) = _$DiarySearchHitCopyWithImpl;
@useResult
$Res call({
 Diary diary, String excerpt, bool keyword, double? similarity
});


$DiaryCopyWith<$Res> get diary;

}
/// @nodoc
class _$DiarySearchHitCopyWithImpl<$Res>
    implements $DiarySearchHitCopyWith<$Res> {
  _$DiarySearchHitCopyWithImpl(this._self, this._then);

  final DiarySearchHit _self;
  final $Res Function(DiarySearchHit) _then;

/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? diary = null,Object? excerpt = null,Object? keyword = null,Object? similarity = freezed,}) {
  return _then(DiarySearchHit(
diary: null == diary ? _self.diary : diary // ignore: cast_nullable_to_non_nullable
as Diary,excerpt: null == excerpt ? _self.excerpt : excerpt // ignore: cast_nullable_to_non_nullable
as String,keyword: null == keyword ? _self.keyword : keyword // ignore: cast_nullable_to_non_nullable
as bool,similarity: freezed == similarity ? _self.similarity : similarity // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}
/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DiaryCopyWith<$Res> get diary {
  
  return $DiaryCopyWith<$Res>(_self.diary, (value) {
    return _then(_self.copyWith(diary: value));
  });
}
}



/// @nodoc


class _DiarySearchHit implements DiarySearchHit {
  const _DiarySearchHit({required this.diary, required this.excerpt, this.keyword = true, this.similarity});
  

@override final  Diary diary;
@override final  String excerpt;
@override@JsonKey() final  bool keyword;
@override final  double? similarity;

/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiarySearchHitCopyWith<_DiarySearchHit> get copyWith => __$DiarySearchHitCopyWithImpl<_DiarySearchHit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiarySearchHit&&(identical(other.diary, diary) || other.diary == diary)&&(identical(other.excerpt, excerpt) || other.excerpt == excerpt)&&(identical(other.keyword, keyword) || other.keyword == keyword)&&(identical(other.similarity, similarity) || other.similarity == similarity));
}


@override
int get hashCode {
    return Object.hash(runtimeType,diary,excerpt,keyword,similarity);
}

@override
String toString() {
    return 'DiarySearchHit(diary: $diary, excerpt: $excerpt, keyword: $keyword, similarity: $similarity)';
}


}

/// @nodoc
abstract mixin class _$DiarySearchHitCopyWith<$Res> implements $DiarySearchHitCopyWith<$Res> {
  factory _$DiarySearchHitCopyWith(_DiarySearchHit value, $Res Function(_DiarySearchHit) _then) = __$DiarySearchHitCopyWithImpl;
@override @useResult
$Res call({
 Diary diary, String excerpt, bool keyword, double? similarity
});


@override $DiaryCopyWith<$Res> get diary;

}
/// @nodoc
class __$DiarySearchHitCopyWithImpl<$Res>
    implements _$DiarySearchHitCopyWith<$Res> {
  __$DiarySearchHitCopyWithImpl(this._self, this._then);

  final _DiarySearchHit _self;
  final $Res Function(_DiarySearchHit) _then;

/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? diary = null,Object? excerpt = null,Object? keyword = null,Object? similarity = freezed,}) {
  return _then(_DiarySearchHit(
diary: null == diary ? _self.diary : diary // ignore: cast_nullable_to_non_nullable
as Diary,excerpt: null == excerpt ? _self.excerpt : excerpt // ignore: cast_nullable_to_non_nullable
as String,keyword: null == keyword ? _self.keyword : keyword // ignore: cast_nullable_to_non_nullable
as bool,similarity: freezed == similarity ? _self.similarity : similarity // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

/// Create a copy of DiarySearchHit
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DiaryCopyWith<$Res> get diary {
  
  return $DiaryCopyWith<$Res>(_self.diary, (value) {
    return _then(_self.copyWith(diary: value));
  });
}
}

// dart format on
