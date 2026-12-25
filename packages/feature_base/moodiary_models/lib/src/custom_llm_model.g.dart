// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'custom_llm_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CustomLlmModel _$CustomLlmModelFromJson(Map<String, dynamic> json) =>
    _CustomLlmModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      contextLimit: (json['contextLimit'] as num?)?.toInt() ?? 128000,
      outputLimit: (json['outputLimit'] as num?)?.toInt() ?? 8192,
      toolCall: json['toolCall'] as bool? ?? true,
      reasoning: json['reasoning'] as bool? ?? false,
      attachment: json['attachment'] as bool? ?? false,
    );

Map<String, dynamic> _$CustomLlmModelToJson(_CustomLlmModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'contextLimit': instance.contextLimit,
      'outputLimit': instance.outputLimit,
      'toolCall': instance.toolCall,
      'reasoning': instance.reasoning,
      'attachment': instance.attachment,
    };
