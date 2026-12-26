import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

String reasoningLevelLabel(String level, Translations l10n) => switch (level) {
  reasoningOnValue => l10n.assistant.localThinking,
  reasoningOffValue => l10n.assistant.reasoningOff,
  'minimal' => l10n.assistant.reasoningLevelMinimal,
  'low' => l10n.assistant.reasoningLevelLow,
  'medium' => l10n.assistant.reasoningLevelMedium,
  'high' => l10n.assistant.reasoningLevelHigh,
  'max' => l10n.assistant.reasoningLevelMax,
  _ => level,
};
