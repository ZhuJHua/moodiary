// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'llm_provider.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LlmProvider {

 String get id; String get name; String get type; String get baseUrl; String get defaultModel; DateTime get createdAt; int get sortOrder; String get presetId; List<String> get models; List<CustomLlmModel> get customModels; bool get toolCall; bool get reasoning; bool get attachment;
/// Create a copy of LlmProvider
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LlmProviderCopyWith<LlmProvider> get copyWith => _$LlmProviderCopyWithImpl<LlmProvider>(this as LlmProvider, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LlmProvider;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LlmProvider&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.baseUrl, _this.baseUrl) || other.baseUrl == _this.baseUrl)&&(identical(other.defaultModel, _this.defaultModel) || other.defaultModel == _this.defaultModel)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.presetId, _this.presetId) || other.presetId == _this.presetId)&&const DeepCollectionEquality().equals(other.models, _this.models)&&const DeepCollectionEquality().equals(other.customModels, _this.customModels)&&(identical(other.toolCall, _this.toolCall) || other.toolCall == _this.toolCall)&&(identical(other.reasoning, _this.reasoning) || other.reasoning == _this.reasoning)&&(identical(other.attachment, _this.attachment) || other.attachment == _this.attachment));
}


@override
int get hashCode {
  final _this = this as LlmProvider;
  return Object.hash(runtimeType,_this.id,_this.name,_this.type,_this.baseUrl,_this.defaultModel,_this.createdAt,_this.sortOrder,_this.presetId,const DeepCollectionEquality().hash(_this.models),const DeepCollectionEquality().hash(_this.customModels),_this.toolCall,_this.reasoning,_this.attachment);
}

@override
String toString() {
  final _this = this as LlmProvider;
  return 'LlmProvider(id: ${_this.id}, name: ${_this.name}, type: ${_this.type}, baseUrl: ${_this.baseUrl}, defaultModel: ${_this.defaultModel}, createdAt: ${_this.createdAt}, sortOrder: ${_this.sortOrder}, presetId: ${_this.presetId}, models: ${_this.models}, customModels: ${_this.customModels}, toolCall: ${_this.toolCall}, reasoning: ${_this.reasoning}, attachment: ${_this.attachment})';
}


}

/// @nodoc
abstract mixin class $LlmProviderCopyWith<$Res>  {
  factory $LlmProviderCopyWith(LlmProvider value, $Res Function(LlmProvider) _then) = _$LlmProviderCopyWithImpl;
@useResult
$Res call({
 String id, String name, String type, String baseUrl, String defaultModel, DateTime createdAt, int sortOrder, String presetId, List<String> models, List<CustomLlmModel> customModels, bool toolCall, bool reasoning, bool attachment
});




}
/// @nodoc
class _$LlmProviderCopyWithImpl<$Res>
    implements $LlmProviderCopyWith<$Res> {
  _$LlmProviderCopyWithImpl(this._self, this._then);

  final LlmProvider _self;
  final $Res Function(LlmProvider) _then;

/// Create a copy of LlmProvider
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? type = null,Object? baseUrl = null,Object? defaultModel = null,Object? createdAt = null,Object? sortOrder = null,Object? presetId = null,Object? models = null,Object? customModels = null,Object? toolCall = null,Object? reasoning = null,Object? attachment = null,}) {
  return _then(LlmProvider(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,baseUrl: null == baseUrl ? _self.baseUrl : baseUrl // ignore: cast_nullable_to_non_nullable
as String,defaultModel: null == defaultModel ? _self.defaultModel : defaultModel // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,presetId: null == presetId ? _self.presetId : presetId // ignore: cast_nullable_to_non_nullable
as String,models: null == models ? _self.models : models // ignore: cast_nullable_to_non_nullable
as List<String>,customModels: null == customModels ? _self.customModels : customModels // ignore: cast_nullable_to_non_nullable
as List<CustomLlmModel>,toolCall: null == toolCall ? _self.toolCall : toolCall // ignore: cast_nullable_to_non_nullable
as bool,reasoning: null == reasoning ? _self.reasoning : reasoning // ignore: cast_nullable_to_non_nullable
as bool,attachment: null == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}



/// @nodoc


class _LlmProvider extends LlmProvider {
  const _LlmProvider({required this.id, required this.name, required this.type, required this.baseUrl, required this.defaultModel, required this.createdAt, required this.sortOrder, this.presetId = '',  List<String> models = const <String>[],  List<CustomLlmModel> customModels = const <CustomLlmModel>[], this.toolCall = false, this.reasoning = false, this.attachment = false}): _models = models,_customModels = customModels,super._();
  

@override final  String id;
@override final  String name;
@override final  String type;
@override final  String baseUrl;
@override final  String defaultModel;
@override final  DateTime createdAt;
@override final  int sortOrder;
@override@JsonKey() final  String presetId;
 final  List<String> _models;
@override@JsonKey() List<String> get models {
  if (_models is EqualUnmodifiableListView) return _models;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_models);
}

 final  List<CustomLlmModel> _customModels;
@override@JsonKey() List<CustomLlmModel> get customModels {
  if (_customModels is EqualUnmodifiableListView) return _customModels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_customModels);
}

@override@JsonKey() final  bool toolCall;
@override@JsonKey() final  bool reasoning;
@override@JsonKey() final  bool attachment;

/// Create a copy of LlmProvider
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LlmProviderCopyWith<_LlmProvider> get copyWith => __$LlmProviderCopyWithImpl<_LlmProvider>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LlmProvider&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.type, type) || other.type == type)&&(identical(other.baseUrl, baseUrl) || other.baseUrl == baseUrl)&&(identical(other.defaultModel, defaultModel) || other.defaultModel == defaultModel)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.presetId, presetId) || other.presetId == presetId)&&const DeepCollectionEquality().equals(other.models, _models)&&const DeepCollectionEquality().equals(other.customModels, _customModels)&&(identical(other.toolCall, toolCall) || other.toolCall == toolCall)&&(identical(other.reasoning, reasoning) || other.reasoning == reasoning)&&(identical(other.attachment, attachment) || other.attachment == attachment));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,type,baseUrl,defaultModel,createdAt,sortOrder,presetId,const DeepCollectionEquality().hash(_models),const DeepCollectionEquality().hash(_customModels),toolCall,reasoning,attachment);
}

@override
String toString() {
    return 'LlmProvider(id: $id, name: $name, type: $type, baseUrl: $baseUrl, defaultModel: $defaultModel, createdAt: $createdAt, sortOrder: $sortOrder, presetId: $presetId, models: $models, customModels: $customModels, toolCall: $toolCall, reasoning: $reasoning, attachment: $attachment)';
}


}

/// @nodoc
abstract mixin class _$LlmProviderCopyWith<$Res> implements $LlmProviderCopyWith<$Res> {
  factory _$LlmProviderCopyWith(_LlmProvider value, $Res Function(_LlmProvider) _then) = __$LlmProviderCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String type, String baseUrl, String defaultModel, DateTime createdAt, int sortOrder, String presetId, List<String> models, List<CustomLlmModel> customModels, bool toolCall, bool reasoning, bool attachment
});




}
/// @nodoc
class __$LlmProviderCopyWithImpl<$Res>
    implements _$LlmProviderCopyWith<$Res> {
  __$LlmProviderCopyWithImpl(this._self, this._then);

  final _LlmProvider _self;
  final $Res Function(_LlmProvider) _then;

/// Create a copy of LlmProvider
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? type = null,Object? baseUrl = null,Object? defaultModel = null,Object? createdAt = null,Object? sortOrder = null,Object? presetId = null,Object? models = null,Object? customModels = null,Object? toolCall = null,Object? reasoning = null,Object? attachment = null,}) {
  return _then(_LlmProvider(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,baseUrl: null == baseUrl ? _self.baseUrl : baseUrl // ignore: cast_nullable_to_non_nullable
as String,defaultModel: null == defaultModel ? _self.defaultModel : defaultModel // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,presetId: null == presetId ? _self.presetId : presetId // ignore: cast_nullable_to_non_nullable
as String,models: null == models ? _self._models : models // ignore: cast_nullable_to_non_nullable
as List<String>,customModels: null == customModels ? _self._customModels : customModels // ignore: cast_nullable_to_non_nullable
as List<CustomLlmModel>,toolCall: null == toolCall ? _self.toolCall : toolCall // ignore: cast_nullable_to_non_nullable
as bool,reasoning: null == reasoning ? _self.reasoning : reasoning // ignore: cast_nullable_to_non_nullable
as bool,attachment: null == attachment ? _self.attachment : attachment // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
