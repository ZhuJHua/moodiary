// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'search_controller.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$DiarySearchState {

 List<DiarySearchHit> get results; int get totalCount;/// Found by meaning only, best first. [relatedHits] follows [sort].
 List<DiarySearchHit> get related; bool get findingRelated; bool get isSearching; bool get isLoadingMore; Duration? get elapsed; String get query; String? get categoryId; String? get tagName; String? get placeId; bool get browsing; DateRangePreset get datePreset; DateTime? get customStart; DateTime? get customEnd; SearchSort get sort;
/// Create a copy of DiarySearchState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiarySearchStateCopyWith<DiarySearchState> get copyWith => _$DiarySearchStateCopyWithImpl<DiarySearchState>(this as DiarySearchState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as DiarySearchState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiarySearchState&&const DeepCollectionEquality().equals(other.results, _this.results)&&(identical(other.totalCount, _this.totalCount) || other.totalCount == _this.totalCount)&&const DeepCollectionEquality().equals(other.related, _this.related)&&(identical(other.findingRelated, _this.findingRelated) || other.findingRelated == _this.findingRelated)&&(identical(other.isSearching, _this.isSearching) || other.isSearching == _this.isSearching)&&(identical(other.isLoadingMore, _this.isLoadingMore) || other.isLoadingMore == _this.isLoadingMore)&&(identical(other.elapsed, _this.elapsed) || other.elapsed == _this.elapsed)&&(identical(other.query, _this.query) || other.query == _this.query)&&(identical(other.categoryId, _this.categoryId) || other.categoryId == _this.categoryId)&&(identical(other.tagName, _this.tagName) || other.tagName == _this.tagName)&&(identical(other.placeId, _this.placeId) || other.placeId == _this.placeId)&&(identical(other.browsing, _this.browsing) || other.browsing == _this.browsing)&&(identical(other.datePreset, _this.datePreset) || other.datePreset == _this.datePreset)&&(identical(other.customStart, _this.customStart) || other.customStart == _this.customStart)&&(identical(other.customEnd, _this.customEnd) || other.customEnd == _this.customEnd)&&(identical(other.sort, _this.sort) || other.sort == _this.sort));
}


@override
int get hashCode {
  final _this = this as DiarySearchState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.results),_this.totalCount,const DeepCollectionEquality().hash(_this.related),_this.findingRelated,_this.isSearching,_this.isLoadingMore,_this.elapsed,_this.query,_this.categoryId,_this.tagName,_this.placeId,_this.browsing,_this.datePreset,_this.customStart,_this.customEnd,_this.sort);
}

@override
String toString() {
  final _this = this as DiarySearchState;
  return 'DiarySearchState(results: ${_this.results}, totalCount: ${_this.totalCount}, related: ${_this.related}, findingRelated: ${_this.findingRelated}, isSearching: ${_this.isSearching}, isLoadingMore: ${_this.isLoadingMore}, elapsed: ${_this.elapsed}, query: ${_this.query}, categoryId: ${_this.categoryId}, tagName: ${_this.tagName}, placeId: ${_this.placeId}, browsing: ${_this.browsing}, datePreset: ${_this.datePreset}, customStart: ${_this.customStart}, customEnd: ${_this.customEnd}, sort: ${_this.sort})';
}


}

/// @nodoc
abstract mixin class $DiarySearchStateCopyWith<$Res>  {
  factory $DiarySearchStateCopyWith(DiarySearchState value, $Res Function(DiarySearchState) _then) = _$DiarySearchStateCopyWithImpl;
@useResult
$Res call({
 List<DiarySearchHit> results, int totalCount, List<DiarySearchHit> related, bool findingRelated, bool isSearching, bool isLoadingMore, Duration? elapsed, String query, String? categoryId, String? tagName, String? placeId, bool browsing, DateRangePreset datePreset, DateTime? customStart, DateTime? customEnd, SearchSort sort
});




}
/// @nodoc
class _$DiarySearchStateCopyWithImpl<$Res>
    implements $DiarySearchStateCopyWith<$Res> {
  _$DiarySearchStateCopyWithImpl(this._self, this._then);

  final DiarySearchState _self;
  final $Res Function(DiarySearchState) _then;

/// Create a copy of DiarySearchState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? results = null,Object? totalCount = null,Object? related = null,Object? findingRelated = null,Object? isSearching = null,Object? isLoadingMore = null,Object? elapsed = freezed,Object? query = null,Object? categoryId = freezed,Object? tagName = freezed,Object? placeId = freezed,Object? browsing = null,Object? datePreset = null,Object? customStart = freezed,Object? customEnd = freezed,Object? sort = null,}) {
  return _then(DiarySearchState(
results: null == results ? _self.results : results // ignore: cast_nullable_to_non_nullable
as List<DiarySearchHit>,totalCount: null == totalCount ? _self.totalCount : totalCount // ignore: cast_nullable_to_non_nullable
as int,related: null == related ? _self.related : related // ignore: cast_nullable_to_non_nullable
as List<DiarySearchHit>,findingRelated: null == findingRelated ? _self.findingRelated : findingRelated // ignore: cast_nullable_to_non_nullable
as bool,isSearching: null == isSearching ? _self.isSearching : isSearching // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,elapsed: freezed == elapsed ? _self.elapsed : elapsed // ignore: cast_nullable_to_non_nullable
as Duration?,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,tagName: freezed == tagName ? _self.tagName : tagName // ignore: cast_nullable_to_non_nullable
as String?,placeId: freezed == placeId ? _self.placeId : placeId // ignore: cast_nullable_to_non_nullable
as String?,browsing: null == browsing ? _self.browsing : browsing // ignore: cast_nullable_to_non_nullable
as bool,datePreset: null == datePreset ? _self.datePreset : datePreset // ignore: cast_nullable_to_non_nullable
as DateRangePreset,customStart: freezed == customStart ? _self.customStart : customStart // ignore: cast_nullable_to_non_nullable
as DateTime?,customEnd: freezed == customEnd ? _self.customEnd : customEnd // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as SearchSort,
  ));
}

}



/// @nodoc


class _DiarySearchState extends DiarySearchState {
  const _DiarySearchState({ List<DiarySearchHit> results = const [], this.totalCount = 0,  List<DiarySearchHit> related = const [], this.findingRelated = false, this.isSearching = false, this.isLoadingMore = false, this.elapsed, this.query = '', this.categoryId, this.tagName, this.placeId, this.browsing = false, this.datePreset = DateRangePreset.all, this.customStart, this.customEnd, this.sort = SearchSort.relevance}): _results = results,_related = related,super._();
  

 final  List<DiarySearchHit> _results;
@override@JsonKey() List<DiarySearchHit> get results {
  if (_results is EqualUnmodifiableListView) return _results;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_results);
}

@override@JsonKey() final  int totalCount;
/// Found by meaning only, best first. [relatedHits] follows [sort].
 final  List<DiarySearchHit> _related;
/// Found by meaning only, best first. [relatedHits] follows [sort].
@override@JsonKey() List<DiarySearchHit> get related {
  if (_related is EqualUnmodifiableListView) return _related;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_related);
}

@override@JsonKey() final  bool findingRelated;
@override@JsonKey() final  bool isSearching;
@override@JsonKey() final  bool isLoadingMore;
@override final  Duration? elapsed;
@override@JsonKey() final  String query;
@override final  String? categoryId;
@override final  String? tagName;
@override final  String? placeId;
@override@JsonKey() final  bool browsing;
@override@JsonKey() final  DateRangePreset datePreset;
@override final  DateTime? customStart;
@override final  DateTime? customEnd;
@override@JsonKey() final  SearchSort sort;

/// Create a copy of DiarySearchState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiarySearchStateCopyWith<_DiarySearchState> get copyWith => __$DiarySearchStateCopyWithImpl<_DiarySearchState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiarySearchState&&const DeepCollectionEquality().equals(other.results, _results)&&(identical(other.totalCount, totalCount) || other.totalCount == totalCount)&&const DeepCollectionEquality().equals(other.related, _related)&&(identical(other.findingRelated, findingRelated) || other.findingRelated == findingRelated)&&(identical(other.isSearching, isSearching) || other.isSearching == isSearching)&&(identical(other.isLoadingMore, isLoadingMore) || other.isLoadingMore == isLoadingMore)&&(identical(other.elapsed, elapsed) || other.elapsed == elapsed)&&(identical(other.query, query) || other.query == query)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.tagName, tagName) || other.tagName == tagName)&&(identical(other.placeId, placeId) || other.placeId == placeId)&&(identical(other.browsing, browsing) || other.browsing == browsing)&&(identical(other.datePreset, datePreset) || other.datePreset == datePreset)&&(identical(other.customStart, customStart) || other.customStart == customStart)&&(identical(other.customEnd, customEnd) || other.customEnd == customEnd)&&(identical(other.sort, sort) || other.sort == sort));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_results),totalCount,const DeepCollectionEquality().hash(_related),findingRelated,isSearching,isLoadingMore,elapsed,query,categoryId,tagName,placeId,browsing,datePreset,customStart,customEnd,sort);
}

@override
String toString() {
    return 'DiarySearchState(results: $results, totalCount: $totalCount, related: $related, findingRelated: $findingRelated, isSearching: $isSearching, isLoadingMore: $isLoadingMore, elapsed: $elapsed, query: $query, categoryId: $categoryId, tagName: $tagName, placeId: $placeId, browsing: $browsing, datePreset: $datePreset, customStart: $customStart, customEnd: $customEnd, sort: $sort)';
}


}

/// @nodoc
abstract mixin class _$DiarySearchStateCopyWith<$Res> implements $DiarySearchStateCopyWith<$Res> {
  factory _$DiarySearchStateCopyWith(_DiarySearchState value, $Res Function(_DiarySearchState) _then) = __$DiarySearchStateCopyWithImpl;
@override @useResult
$Res call({
 List<DiarySearchHit> results, int totalCount, List<DiarySearchHit> related, bool findingRelated, bool isSearching, bool isLoadingMore, Duration? elapsed, String query, String? categoryId, String? tagName, String? placeId, bool browsing, DateRangePreset datePreset, DateTime? customStart, DateTime? customEnd, SearchSort sort
});




}
/// @nodoc
class __$DiarySearchStateCopyWithImpl<$Res>
    implements _$DiarySearchStateCopyWith<$Res> {
  __$DiarySearchStateCopyWithImpl(this._self, this._then);

  final _DiarySearchState _self;
  final $Res Function(_DiarySearchState) _then;

/// Create a copy of DiarySearchState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? results = null,Object? totalCount = null,Object? related = null,Object? findingRelated = null,Object? isSearching = null,Object? isLoadingMore = null,Object? elapsed = freezed,Object? query = null,Object? categoryId = freezed,Object? tagName = freezed,Object? placeId = freezed,Object? browsing = null,Object? datePreset = null,Object? customStart = freezed,Object? customEnd = freezed,Object? sort = null,}) {
  return _then(_DiarySearchState(
results: null == results ? _self._results : results // ignore: cast_nullable_to_non_nullable
as List<DiarySearchHit>,totalCount: null == totalCount ? _self.totalCount : totalCount // ignore: cast_nullable_to_non_nullable
as int,related: null == related ? _self._related : related // ignore: cast_nullable_to_non_nullable
as List<DiarySearchHit>,findingRelated: null == findingRelated ? _self.findingRelated : findingRelated // ignore: cast_nullable_to_non_nullable
as bool,isSearching: null == isSearching ? _self.isSearching : isSearching // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,elapsed: freezed == elapsed ? _self.elapsed : elapsed // ignore: cast_nullable_to_non_nullable
as Duration?,query: null == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as String,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,tagName: freezed == tagName ? _self.tagName : tagName // ignore: cast_nullable_to_non_nullable
as String?,placeId: freezed == placeId ? _self.placeId : placeId // ignore: cast_nullable_to_non_nullable
as String?,browsing: null == browsing ? _self.browsing : browsing // ignore: cast_nullable_to_non_nullable
as bool,datePreset: null == datePreset ? _self.datePreset : datePreset // ignore: cast_nullable_to_non_nullable
as DateRangePreset,customStart: freezed == customStart ? _self.customStart : customStart // ignore: cast_nullable_to_non_nullable
as DateTime?,customEnd: freezed == customEnd ? _self.customEnd : customEnd // ignore: cast_nullable_to_non_nullable
as DateTime?,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as SearchSort,
  ));
}


}

// dart format on
