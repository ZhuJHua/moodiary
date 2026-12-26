import 'package:freezed_annotation/freezed_annotation.dart';

part 'custom_llm_model.freezed.dart';
part 'custom_llm_model.g.dart';

@freezed
abstract class CustomLlmModel with _$CustomLlmModel {
  static const int defaultContextLimit = 128000;
  static const int defaultOutputLimit = 8192;

  const factory CustomLlmModel({
    required String id,
    @Default('') String name,
    @Default(128000) int contextLimit,
    @Default(8192) int outputLimit,
    @Default(true) bool toolCall,
    @Default(false) bool reasoning,
    @Default(false) bool attachment,
  }) = _CustomLlmModel;

  const CustomLlmModel._();

  factory CustomLlmModel.fromJson(Map<String, dynamic> json) =>
      _$CustomLlmModelFromJson(json);

  String get displayName => name.trim().isEmpty ? id : name.trim();
}
