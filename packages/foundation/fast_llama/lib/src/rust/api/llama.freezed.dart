// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'llama.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GenerationEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerationEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'GenerationEvent()';
}


}

/// @nodoc
class $GenerationEventCopyWith<$Res>  {
$GenerationEventCopyWith(GenerationEvent _, $Res Function(GenerationEvent) __);
}



/// @nodoc


class GenerationEvent_Progress extends GenerationEvent {
  const GenerationEvent_Progress({required this.processed, required this.total}): super._();
  

 final  int processed;
 final  int total;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GenerationEvent_ProgressCopyWith<GenerationEvent_Progress> get copyWith => _$GenerationEvent_ProgressCopyWithImpl<GenerationEvent_Progress>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerationEvent_Progress&&(identical(other.processed, processed) || other.processed == processed)&&(identical(other.total, total) || other.total == total));
}


@override
int get hashCode {
    return Object.hash(runtimeType,processed,total);
}

@override
String toString() {
    return 'GenerationEvent.progress(processed: $processed, total: $total)';
}


}

/// @nodoc
abstract mixin class $GenerationEvent_ProgressCopyWith<$Res> implements $GenerationEventCopyWith<$Res> {
  factory $GenerationEvent_ProgressCopyWith(GenerationEvent_Progress value, $Res Function(GenerationEvent_Progress) _then) = _$GenerationEvent_ProgressCopyWithImpl;
@useResult
$Res call({
 int processed, int total
});




}
/// @nodoc
class _$GenerationEvent_ProgressCopyWithImpl<$Res>
    implements $GenerationEvent_ProgressCopyWith<$Res> {
  _$GenerationEvent_ProgressCopyWithImpl(this._self, this._then);

  final GenerationEvent_Progress _self;
  final $Res Function(GenerationEvent_Progress) _then;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? processed = null,Object? total = null,}) {
  return _then(GenerationEvent_Progress(
processed: null == processed ? _self.processed : processed // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class GenerationEvent_Text extends GenerationEvent {
  const GenerationEvent_Text({required this.text}): super._();
  

 final  String text;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GenerationEvent_TextCopyWith<GenerationEvent_Text> get copyWith => _$GenerationEvent_TextCopyWithImpl<GenerationEvent_Text>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerationEvent_Text&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'GenerationEvent.text(text: $text)';
}


}

/// @nodoc
abstract mixin class $GenerationEvent_TextCopyWith<$Res> implements $GenerationEventCopyWith<$Res> {
  factory $GenerationEvent_TextCopyWith(GenerationEvent_Text value, $Res Function(GenerationEvent_Text) _then) = _$GenerationEvent_TextCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$GenerationEvent_TextCopyWithImpl<$Res>
    implements $GenerationEvent_TextCopyWith<$Res> {
  _$GenerationEvent_TextCopyWithImpl(this._self, this._then);

  final GenerationEvent_Text _self;
  final $Res Function(GenerationEvent_Text) _then;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(GenerationEvent_Text(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class GenerationEvent_Finished extends GenerationEvent {
  const GenerationEvent_Finished({required this.promptTokens, required this.generatedTokens, required this.truncated}): super._();
  

 final  int promptTokens;
 final  int generatedTokens;
/// Stopped by the token limit rather than by the model.
 final  bool truncated;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GenerationEvent_FinishedCopyWith<GenerationEvent_Finished> get copyWith => _$GenerationEvent_FinishedCopyWithImpl<GenerationEvent_Finished>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerationEvent_Finished&&(identical(other.promptTokens, promptTokens) || other.promptTokens == promptTokens)&&(identical(other.generatedTokens, generatedTokens) || other.generatedTokens == generatedTokens)&&(identical(other.truncated, truncated) || other.truncated == truncated));
}


@override
int get hashCode {
    return Object.hash(runtimeType,promptTokens,generatedTokens,truncated);
}

@override
String toString() {
    return 'GenerationEvent.finished(promptTokens: $promptTokens, generatedTokens: $generatedTokens, truncated: $truncated)';
}


}

/// @nodoc
abstract mixin class $GenerationEvent_FinishedCopyWith<$Res> implements $GenerationEventCopyWith<$Res> {
  factory $GenerationEvent_FinishedCopyWith(GenerationEvent_Finished value, $Res Function(GenerationEvent_Finished) _then) = _$GenerationEvent_FinishedCopyWithImpl;
@useResult
$Res call({
 int promptTokens, int generatedTokens, bool truncated
});




}
/// @nodoc
class _$GenerationEvent_FinishedCopyWithImpl<$Res>
    implements $GenerationEvent_FinishedCopyWith<$Res> {
  _$GenerationEvent_FinishedCopyWithImpl(this._self, this._then);

  final GenerationEvent_Finished _self;
  final $Res Function(GenerationEvent_Finished) _then;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? promptTokens = null,Object? generatedTokens = null,Object? truncated = null,}) {
  return _then(GenerationEvent_Finished(
promptTokens: null == promptTokens ? _self.promptTokens : promptTokens // ignore: cast_nullable_to_non_nullable
as int,generatedTokens: null == generatedTokens ? _self.generatedTokens : generatedTokens // ignore: cast_nullable_to_non_nullable
as int,truncated: null == truncated ? _self.truncated : truncated // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class GenerationEvent_Failed extends GenerationEvent {
  const GenerationEvent_Failed({required this.error}): super._();
  

 final  LlamaError error;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GenerationEvent_FailedCopyWith<GenerationEvent_Failed> get copyWith => _$GenerationEvent_FailedCopyWithImpl<GenerationEvent_Failed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerationEvent_Failed&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,error);
}

@override
String toString() {
    return 'GenerationEvent.failed(error: $error)';
}


}

/// @nodoc
abstract mixin class $GenerationEvent_FailedCopyWith<$Res> implements $GenerationEventCopyWith<$Res> {
  factory $GenerationEvent_FailedCopyWith(GenerationEvent_Failed value, $Res Function(GenerationEvent_Failed) _then) = _$GenerationEvent_FailedCopyWithImpl;
@useResult
$Res call({
 LlamaError error
});




}
/// @nodoc
class _$GenerationEvent_FailedCopyWithImpl<$Res>
    implements $GenerationEvent_FailedCopyWith<$Res> {
  _$GenerationEvent_FailedCopyWithImpl(this._self, this._then);

  final GenerationEvent_Failed _self;
  final $Res Function(GenerationEvent_Failed) _then;

/// Create a copy of GenerationEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? error = null,}) {
  return _then(GenerationEvent_Failed(
error: null == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as LlamaError,
  ));
}


}

// dart format on
