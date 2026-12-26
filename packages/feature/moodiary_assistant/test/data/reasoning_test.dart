import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_models/moodiary_models.dart';

LlmModelPreset _model({
  bool reasoning = true,
  List<ReasoningControl>? options,
  int? outputLimit,
}) => LlmModelPreset(
  id: 'm',
  name: 'M',
  protocol: AssistantProviderType.openaiCompletions,
  baseUrl: '',
  reasoning: reasoning,
  reasoningOptions: options,
  outputLimit: outputLimit,
);

void main() {
  group('reasoningLevelsFor', () {
    test('effort 型给出目录里的档位', () {
      final levels = reasoningLevelsFor(
        _model(
          options: const [
            ReasoningControl(
              type: ReasoningControlType.effort,
              values: ['low', 'medium', 'high', 'xhigh'],
            ),
          ],
        ),
      );
      expect(levels, ['low', 'medium', 'high', 'xhigh']);
    });

    test('none 不单独占一档（它就是我们的「关」）', () {
      final levels = reasoningLevelsFor(
        _model(
          options: const [
            ReasoningControl(
              type: ReasoningControlType.effort,
              values: ['none', 'high'],
            ),
          ],
        ),
      );
      expect(levels, ['high']);
    });

    test('只有 budget_tokens 时给固定三档', () {
      final levels = reasoningLevelsFor(
        _model(
          options: const [
            ReasoningControl(
              type: ReasoningControlType.budgetTokens,
              min: 1024,
            ),
          ],
        ),
      );
      expect(levels, assistantBudgetLevels);
    });

    test('只有 toggle 时不给控件——目录不给字段名，做不出真开关', () {
      final levels = reasoningLevelsFor(
        _model(
          options: const [ReasoningControl(type: ReasoningControlType.toggle)],
        ),
      );
      expect(levels, isEmpty);
    });

    test('空 options 表示「会思考但无从控制」，同样不给控件', () {
      expect(reasoningLevelsFor(_model(options: const [])), isEmpty);
    });

    test('不推理的模型不给控件', () {
      expect(reasoningLevelsFor(_model(reasoning: false)), isEmpty);
      expect(reasoningLevelsFor(null), isEmpty);
    });
  });

  group('effectiveReasoningLevel', () {
    const levels = ['low', 'medium', 'high'];

    test('没设过 = 跟随模型，取目录第一档', () {
      expect(effectiveReasoningLevel(stored: null, levels: levels), 'low');
      expect(effectiveReasoningLevel(stored: '', levels: levels), 'low');
    });

    test('显式关闭什么都不发', () {
      expect(
        effectiveReasoningLevel(stored: reasoningOffValue, levels: levels),
        '',
      );
    });

    test('显式档位原样用', () {
      expect(effectiveReasoningLevel(stored: 'high', levels: levels), 'high');
    });

    test('新模型不支持这一档时回落到自动档，而不是回落到关', () {
      expect(effectiveReasoningLevel(stored: 'xhigh', levels: levels), 'low');
    });

    test('模型不可控推理时无论存了什么都不发', () {
      expect(effectiveReasoningLevel(stored: 'high', levels: const []), '');
      expect(effectiveReasoningLevel(stored: null, levels: const []), '');
    });
  });

  group('resolveReasoning', () {
    test('空档位 = 关，不注入任何参数', () {
      final r = resolveReasoning(level: '', model: _model(), maxTokens: 8192);
      expect(r.mode, AssistantReasoningMode.off);
    });

    test('effort 型走 effort', () {
      final r = resolveReasoning(
        level: 'high',
        model: _model(
          options: const [
            ReasoningControl(
              type: ReasoningControlType.effort,
              values: ['low', 'high'],
            ),
          ],
        ),
        maxTokens: 8192,
      );
      expect(r.mode, AssistantReasoningMode.effort);
      expect(r.effort, 'high');
    });

    test('只有 budget_tokens 时把档位折算成 token 数并夹进下界', () {
      LlmModelPreset budgetModel() => _model(
        options: const [
          ReasoningControl(type: ReasoningControlType.budgetTokens, min: 1024),
        ],
      );
      final low = resolveReasoning(
        level: 'low',
        model: budgetModel(),
        maxTokens: 8192,
      );
      final high = resolveReasoning(
        level: 'high',
        model: budgetModel(),
        maxTokens: 8192,
      );
      expect(low.mode, AssistantReasoningMode.budget);
      expect(low.budgetTokens, 1024);
      expect(high.budgetTokens, 4096);
      expect(high.budgetTokens, lessThan(8192));
    });

    test('自定义供应商（无目录）按最通用的 effort 下发', () {
      final r = resolveReasoning(level: 'medium', model: null, maxTokens: 8192);
      expect(r.mode, AssistantReasoningMode.effort);
      expect(r.effort, 'medium');
    });
  });

  group('maxTokensFor', () {
    test('以目录的 output limit 为准', () {
      expect(maxTokensFor(32000), 32000);
    });

    test('目录缺失时用兜底值', () {
      expect(maxTokensFor(null), assistantFallbackMaxTokens);
    });

    test('128k 输出的模型被夹到自家上限', () {
      expect(maxTokensFor(128000), assistantMaxTokensCap);
    });
  });
}
