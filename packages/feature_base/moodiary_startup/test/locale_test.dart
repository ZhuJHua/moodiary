import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

void main() {
  group('resolveSystemLanguage', () {
    test('parses hyphenated macOS BCP-47 tags like zh-Hans-CN', () {
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'und',
          systemLocaleTag: 'zh-Hans-CN',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'zh',
          systemLocaleTag: 'en_US',
        ),
        Language.chinese,
      );
    });

    test('parses underscore POSIX tags and falls back to English', () {
      expect(
        resolveSystemLanguage(
          platformLanguageCode: null,
          systemLocaleTag: 'zh_CN.UTF-8',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'C',
          systemLocaleTag: 'fr-FR',
        ),
        Language.english,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'C.UTF-8',
          systemLocaleTag: 'zh_CN',
        ),
        Language.chinese,
      );
      expect(
        resolveSystemLanguage(
          platformLanguageCode: 'fr',
          systemLocaleTag: 'zh-Hans-CN',
        ),
        Language.english,
      );
    });
  });
}
