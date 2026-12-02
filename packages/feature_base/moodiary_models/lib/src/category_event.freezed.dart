// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'category_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CategoryEvent {

 Category get category; bool get fromSync;
/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CategoryEventCopyWith<CategoryEvent> get copyWith => _$CategoryEventCopyWithImpl<CategoryEvent>(this as CategoryEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as CategoryEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CategoryEvent&&(identical(other.category, _this.category) || other.category == _this.category)&&(identical(other.fromSync, _this.fromSync) || other.fromSync == _this.fromSync));
}


@override
int get hashCode {
  final _this = this as CategoryEvent;
  return Object.hash(runtimeType,_this.category,_this.fromSync);
}

@override
String toString() {
  final _this = this as CategoryEvent;
  return 'CategoryEvent(category: ${_this.category}, fromSync: ${_this.fromSync})';
}


}

/// @nodoc
abstract mixin class $CategoryEventCopyWith<$Res>  {
  factory $CategoryEventCopyWith(CategoryEvent value, $Res Function(CategoryEvent) _then) = _$CategoryEventCopyWithImpl;
@useResult
$Res call({
 Category category, bool fromSync
});


$CategoryCopyWith<$Res> get category;

}
/// @nodoc
class _$CategoryEventCopyWithImpl<$Res>
    implements $CategoryEventCopyWith<$Res> {
  _$CategoryEventCopyWithImpl(this._self, this._then);

  final CategoryEvent _self;
  final $Res Function(CategoryEvent) _then;

/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? category = null,Object? fromSync = null,}) {
  return _then(CategoryEvent.upserted(
null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as Category,fromSync: null == fromSync ? _self.fromSync : fromSync // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CategoryCopyWith<$Res> get category {
  
  return $CategoryCopyWith<$Res>(_self.category, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}



/// @nodoc


class CategoryUpserted implements CategoryEvent {
  const CategoryUpserted(this.category, {this.fromSync = false});
  

@override final  Category category;
@override@JsonKey() final  bool fromSync;

/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CategoryUpsertedCopyWith<CategoryUpserted> get copyWith => _$CategoryUpsertedCopyWithImpl<CategoryUpserted>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CategoryUpserted&&(identical(other.category, category) || other.category == category)&&(identical(other.fromSync, fromSync) || other.fromSync == fromSync));
}


@override
int get hashCode {
    return Object.hash(runtimeType,category,fromSync);
}

@override
String toString() {
    return 'CategoryEvent.upserted(category: $category, fromSync: $fromSync)';
}


}

/// @nodoc
abstract mixin class $CategoryUpsertedCopyWith<$Res> implements $CategoryEventCopyWith<$Res> {
  factory $CategoryUpsertedCopyWith(CategoryUpserted value, $Res Function(CategoryUpserted) _then) = _$CategoryUpsertedCopyWithImpl;
@override @useResult
$Res call({
 Category category, bool fromSync
});


@override $CategoryCopyWith<$Res> get category;

}
/// @nodoc
class _$CategoryUpsertedCopyWithImpl<$Res>
    implements $CategoryUpsertedCopyWith<$Res> {
  _$CategoryUpsertedCopyWithImpl(this._self, this._then);

  final CategoryUpserted _self;
  final $Res Function(CategoryUpserted) _then;

/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? category = null,Object? fromSync = null,}) {
  return _then(CategoryUpserted(
null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as Category,fromSync: null == fromSync ? _self.fromSync : fromSync // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of CategoryEvent
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CategoryCopyWith<$Res> get category {
  
  return $CategoryCopyWith<$Res>(_self.category, (value) {
    return _then(_self.copyWith(category: value));
  });
}
}

// dart format on
