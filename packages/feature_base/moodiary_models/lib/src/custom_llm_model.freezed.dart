// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'custom_llm_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CustomLlmModel {

 String get id; String get name; int get contextLimit; int get outputLimit; bool get toolCall; bool get reasoning; bool get attachment;
/// Create a copy of CustomLlmModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomLlmModelCopyWith<CustomLlmModel> get copyWith => _$CustomLlmModelCopyWithImpl<CustomLlmModel>(this as CustomLlmModel, _$identity);

  /// Serializes this CustomLlmModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CustomLlmModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomLlmModel&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.contextLimit, _this.contextLimit) || other.contextLimit == _this.contextLimit)&&(identical(other.outputLimit, _this.outputLimit) || other.outputLimit == _this.outputLimit)&&(identical(other.toolCall, _this.toolCall) || other.toolCall == _this.toolCall)&&(identical(other.reasoning, _this.reasoning) || other.reasoning == _this.reasoning)&&(identical(other.attachment, _this.attachment) || other.attachment == _this.attachment));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CustomLlmModel;
  return Object.hash(runtimeType,_this.id,_this.name,_this.contextLimit,_this.outputLimit,_this.toolCall,_this.reasoning,_this.attachment);
}

@override
String toString() {
  final _this = this as CustomLlmModel;
  return 'CustomLlmModel(id: ${_this.id}, name: ${_this.name}, contextLimit: ${_this.contextLimit}, outputLimit: ${_this.outputLimit}, toolCall: ${_this.toolCall}, reasoning: ${_this.reasoning}, attachment: ${_this.attachment})';
}


}

/// @nodoc
abstract mixin class $CustomLlmModelCopyWith<$Res>  {
  factory $CustomLlmModelCopyWith(CustomLlmModel value, $Res Function(CustomLlmModel) _then) = _$CustomLlmModelCopyWithImpl;
@useResult
$Res call({
 String id, String name, int contextLimit, int outputLimit, bool toolCall, bool reasoning, bool attachment
});




}
/// @nodoc
class _$CustomLlmModelCopyWithImpl<$Res>
    implements $CustomLlmModelCopyWith<$Res> {
  _$CustomLlmModelCopyWithImpl(this._self, this._then);

  final CustomLlmModel _self;
  final $Res Function(CustomLlmModel) _then;

/// Create a copy of CustomLlmModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? contextLimit = null,Object? outputLimit = null,Object? toolCall = null,Object? reasoning = null,Object? attachment = null,}) {
  return _then(CustomLlmModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,contextLimit: null == contextLimit ? _self.contextLimit : contextLimit // ignore: cast_nullable_to_non_nullable
as int,outputLimit: null == outputLimit ? _self.outputLimit : outputLimit // ignore: cast_nullable_to_non_nullable
as int,toolCall: null == toolCall ? _self.toolCall : toolCall // ignore: cast_nullable_to_non_nullable
as bool,reasoning: null == reasoning ? _self.reasoning : reasoning // ignore: cast_nullable_to_non_nullable
as bool,attachment: null == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}



/// @nodoc
@JsonSerializable()

class _CustomLlmModel extends CustomLlmModel {
  const _CustomLlmModel({required this.id, this.name = '', this.contextLimit = 128000, this.outputLimit = 8192, this.toolCall = true, this.reasoning = false, this.attachment = false}): super._();
  factory _CustomLlmModel.fromJson(Map<String, dynamic> json) => _$CustomLlmModelFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;
@override@JsonKey() final  int contextLimit;
@override@JsonKey() final  int outputLimit;
@override@JsonKey() final  bool toolCall;
@override@JsonKey() final  bool reasoning;
@override@JsonKey() final  bool attachment;

/// Create a copy of CustomLlmModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomLlmModelCopyWith<_CustomLlmModel> get copyWith => __$CustomLlmModelCopyWithImpl<_CustomLlmModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CustomLlmModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomLlmModel&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.contextLimit, contextLimit) || other.contextLimit == contextLimit)&&(identical(other.outputLimit, outputLimit) || other.outputLimit == outputLimit)&&(identical(other.toolCall, toolCall) || other.toolCall == toolCall)&&(identical(other.reasoning, reasoning) || other.reasoning == reasoning)&&(identical(other.attachment, attachment) || other.attachment == attachment));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,contextLimit,outputLimit,toolCall,reasoning,attachment);
}

@override
String toString() {
    return 'CustomLlmModel(id: $id, name: $name, contextLimit: $contextLimit, outputLimit: $outputLimit, toolCall: $toolCall, reasoning: $reasoning, attachment: $attachment)';
}


}

/// @nodoc
abstract mixin class _$CustomLlmModelCopyWith<$Res> implements $CustomLlmModelCopyWith<$Res> {
  factory _$CustomLlmModelCopyWith(_CustomLlmModel value, $Res Function(_CustomLlmModel) _then) = __$CustomLlmModelCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int contextLimit, int outputLimit, bool toolCall, bool reasoning, bool attachment
});




}
/// @nodoc
class __$CustomLlmModelCopyWithImpl<$Res>
    implements _$CustomLlmModelCopyWith<$Res> {
  __$CustomLlmModelCopyWithImpl(this._self, this._then);

  final _CustomLlmModel _self;
  final $Res Function(_CustomLlmModel) _then;

/// Create a copy of CustomLlmModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? contextLimit = null,Object? outputLimit = null,Object? toolCall = null,Object? reasoning = null,Object? attachment = null,}) {
  return _then(_CustomLlmModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,contextLimit: null == contextLimit ? _self.contextLimit : contextLimit // ignore: cast_nullable_to_non_nullable
as int,outputLimit: null == outputLimit ? _self.outputLimit : outputLimit // ignore: cast_nullable_to_non_nullable
as int,toolCall: null == toolCall ? _self.toolCall : toolCall // ignore: cast_nullable_to_non_nullable
as bool,reasoning: null == reasoning ? _self.reasoning : reasoning // ignore: cast_nullable_to_non_nullable
as bool,attachment: null == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
