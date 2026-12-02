import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_models/moodiary_models.dart';

void main() {
  test('legacy tag IDs and diary JSON are stable', () {
    final tag = Tag.legacy('Travel');
    expect(tag.id, '00398b23-dea3-58c6-92d5-739a939f7875');
    expect(Tag.normalize(' ##Travel '), 'Travel');
    expect(Tag.normalize(' # \t'), isNull);
    expect(Tag.fromJson(tag.toJson()), tag);
    expect(tag.lastModified.microsecondsSinceEpoch, 0);
    final json = Diary.empty(type: .tiptap).copyWith(tagIds: [tag.id]).toJson();
    expect(json.containsKey('tags'), isFalse);
    expect(Diary.fromJson(json).tagIds, [tag.id]);
    expect(Diary.fromJson(json..remove('tagIds')).tagIds, isEmpty);
  });
  test('Category holds an optional color', () {
    final c = Category.create(categoryName: 'work', color: 0xFF42A5F5);
    expect(c.color, 0xFF42A5F5);
  });

  test('Category color defaults to null when unset', () {
    final c = Category.create(categoryName: 'life');
    expect(c.color, isNull);
  });

  test('DiaryMood JSON round-trips by name and supports unset', () {
    final d = Diary.empty(type: .tiptap).copyWith(mood: .good);
    final json = d.toJson();
    expect(json['mood'], 'good');
    expect(Diary.fromJson(json).mood, DiaryMood.good);
    expect(DiaryMood.fromName('nope'), isNull);
    expect(Diary.empty(type: .tiptap).mood, isNull);
    expect(Diary.fromJson(d.copyWith(mood: null).toJson()).mood, isNull);
    expect(d.copyWith(mood: null).toJson()['mood'], isNull);
    expect(DiaryMood.values.map((m) => m.score), [1, 2, 3, 4, 5]);
  });

  group('DiaryWeather 展示串', () {
    test('有温度：完整形式带度数，紧凑形式只留度数', () {
      const w = DiaryWeather(icon: '100', temp: '26', text: '晴');
      expect(w.displayText, '晴 26°');
      expect(w.compactText, '26°');
    });

    test('手选天气没有温度：两种形式都退回描述，不留裸的度数符号', () {
      const w = DiaryWeather(icon: '305', text: '小雨');
      expect(w.displayText, '小雨');
      expect(w.compactText, '小雨');
    });

    test('空串与 null 同等对待（旧库迁移可能留下空串）', () {
      const w = DiaryWeather(icon: '104', temp: '', text: '阴');
      expect(w.displayText, '阴');
      expect(w.compactText, '阴');
    });

    test('JSON 往返：temp 缺席即 null', () {
      const w = DiaryWeather(icon: '400', text: '小雪');
      expect(DiaryWeather.fromJson(w.toJson()), w);
      expect(DiaryWeather.fromJson({'icon': '400', 'text': '小雪'}).temp, isNull);
    });
  });

  group('ManualWeather', () {
    test('fromCode 认得自己的码，不在候选里的返回 null', () {
      expect(
        ManualWeather.values.map((w) => w.code).toSet(),
        hasLength(ManualWeather.values.length),
      );
      expect(ManualWeather.fromCode('305'), ManualWeather.lightRain);
      expect(ManualWeather.fromCode('313'), isNull);
      expect(ManualWeather.fromCode(''), isNull);
    });
  });

  group('AssistantProviderType.fromId', () {
    test('三个值都认得', () {
      for (final t in AssistantProviderType.values) {
        expect(AssistantProviderType.fromId(t.id), t);
      }
    });

    test('认不出来时回落到兼容面最广的 chat completions', () {
      expect(
        AssistantProviderType.fromId(null),
        AssistantProviderType.openaiCompletions,
      );
      expect(
        AssistantProviderType.fromId('gemini'),
        AssistantProviderType.openaiCompletions,
      );
    });

    test('isAnthropic 只对 messages 协议为真', () {
      expect(AssistantProviderType.anthropicMessages.isAnthropic, isTrue);
      expect(AssistantProviderType.openaiCompletions.isAnthropic, isFalse);
      expect(AssistantProviderType.openaiResponses.isAnthropic, isFalse);
    });
  });

  group('DiarySearchHit', () {
    Diary makeDiary({String id = 'd1', List<String> tags = const ['t1']}) =>
        Diary(
          id: id,
          content: '{"type":"doc"}',
          contentText: 'hello',
          time: DateTime.utc(2026, 1, 2),
          lastModified: DateTime.utc(2026, 1, 2),
          show: true,
          imageName: const [],
          audioName: const [],
          videoName: const [],
          tagIds: tags,
          type: DiaryType.tiptap.value,
        );

    test('supports deep equality, hashCode and copyWith', () {
      final a = DiarySearchHit(
        diary: makeDiary(tags: ['t1']),
        excerpt: 'hello',
      );
      final b = DiarySearchHit(
        diary: makeDiary(tags: ['t1']),
        excerpt: 'hello',
      );
      final c = a.copyWith(excerpt: 'world');
      final d = DiarySearchHit(
        diary: makeDiary(id: 'd2'),
        excerpt: 'hello',
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(c.diary, equals(a.diary));
      expect(a, isNot(equals(d)));
    });
  });
}
