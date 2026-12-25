import 'dart:convert';

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_tools/moodiary_tools.dart';

import '../models/chat.dart';
import 'local_chat.dart';
import 'local_prompt.dart';

int localBodyCharsFor(int contextTokens) {
  if (contextTokens >= 131072) return mcpResultChars;
  if (contextTokens >= 65536) return 80000;
  if (contextTokens >= 32768) return 40000;
  return assistantBodyChars;
}

class LocalTools {
  LocalTools(this.context);
  final ToolContext context;

  Future<LocalAction> prepare(
    String name,
    ChatRow input,
    List<String> ids,
  ) async {
    final item = {...input};
    if (item.remove('category') case final String category) {
      final names = await categoryNames(context.categories);
      final matches = names.keys.where((id) => names[id] == category);
      if (matches.length != 1) {
        throw FormatException(
          'Unknown or ambiguous category. Existing categories: ${jsonEncode(names.values.toList())}',
        );
      }
      item['categoryId'] = matches.single;
    }
    if (item['tag'] case final String tag) {
      final tags = {
        for (final existing in await context.tags.getAllTags()) existing.name,
      };
      if (!tags.contains(tag)) {
        throw FormatException(
          'Unknown tag. Existing tags: ${jsonEncode(tags.toList())}',
        );
      }
    }
    String resolveId(Object? raw) {
      final alias = raw is String ? raw : '';
      final n = RegExp(r'^d[1-9]\d*$').hasMatch(alias)
          ? int.tryParse(alias.substring(1))
          : null;
      if (n == null || n > ids.length) {
        throw const FormatException(
          'Unknown ID. Use an ID returned by search_diaries.',
        );
      }
      return ids[n - 1];
    }

    if (name == 'read') {
      final rawIds = item['ids'];
      if (rawIds is! List || rawIds.isEmpty || rawIds.length > maxBatchRead) {
        throw const FormatException('Provide 1 to $maxBatchRead IDs.');
      }
      item['ids'] = [for (final raw in rawIds) resolveId(raw)];
    } else if (item.containsKey('id')) {
      item['id'] = resolveId(item['id']);
    }
    if (item.remove('start') case final String start) item['startDate'] = start;
    if (item.remove('end') case final String end) item['endDate'] = end;
    final ChatRow args = switch (name) {
      'read' => {'ids': item['ids'], 'linkStyle': 'label'},
      'create' || 'edit' || 'save_memory' => {
        'items': [item],
      },
      _ => item,
    };
    return (
      arguments: args,
      run: () async {
        final data = switch (name) {
          'stats' when args['months'] is int => await _period(
            args['months']! as int,
          ),
          'search_diaries' => (await searchDiariesByMood(args, context)).data,
          _ =>
            (await assistantToolDefinitions
                    .firstWhere((d) => d.name == localToolIds[name])
                    .call(args, context))
                .data,
        };
        final diaries = name == 'save_memory' ? <String>[] : diaryIdsIn(data);
        for (final id in diaries) {
          if (!ids.contains(id)) ids.add(id);
        }
        String aliasOf(String id) => 'd${ids.indexOf(id) + 1}';
        ChatRow entry(Map d) => {
          'id': aliasOf(d['id'] as String),
          'timeLocal': d['timeLocal'].toString().split('.').first,
          'category': d['categoryName'],
          'tags': d['tags'],
          'mood': d['mood'],
          if (d.containsKey('content')) ...{
            'content': d['truncated'] == true
                ? "${d['content']}\n[truncated]"
                : d['content'],
            'truncated': d['truncated'],
          } else
            'excerpt': d['excerpt'],
        };
        ChatRow linkEntry(Map d) => {
          'id': aliasOf(d['id'] as String),
          'timeLocal': d['timeLocal'].toString().split('.').first,
          'preview': d['preview'],
        };
        final hits = (data['hits'] as List? ?? const []).cast<Map>();
        final compact = switch (name) {
          'search_diaries' => {
            'total': data['total'],
            'totalIsLowerBound': data['totalIsLowerBound'],
            if (data['query'] != '')
              'searchedBy': data['meaningRan'] == true
                  ? 'keyword and meaning'
                  : 'keyword only',
            'entries': [
              for (final row in hits)
                if (row['via'] != 'nearest') entry(row),
            ],
            if (hits.any((row) => row['via'] == 'nearest'))
              'maybeRelated': [
                for (final row in hits)
                  if (row['via'] == 'nearest') entry(row),
              ],
          },
          'read' => {
            'entries': [
              for (final row in data['diaries'] as List) entry(row as Map),
            ],
            if ((data['missing'] as List).isNotEmpty)
              'missing': [
                for (final id in (data['missing'] as List).cast<String>())
                  aliasOf(id),
              ],
          },
          'links' => {
            'id': aliasOf(data['id'] as String),
            'forward': [
              for (final row in (data['forward'] as List).cast<Map>())
                linkEntry(row),
            ],
            'backlinks': [
              for (final row in (data['backlinks'] as List).cast<Map>())
                linkEntry(row),
            ],
            if ((data['dangling'] as List).isNotEmpty)
              'danglingCount': (data['dangling'] as List).length,
          },
          'stats' when args['months'] == null => _allTime(data),
          'recall_memory' => {
            'facts': [
              for (final row in data['facts'] as List) (row as Map)['text'],
            ],
            if ((data['facts'] as List).isEmpty)
              'note':
                  'Diaries were not searched. For anything the user may have '
                  'done or written, call search_diaries before answering.',
          },
          'create' || 'edit' || 'save_memory' => [
            for (final row in (data['results'] as List).cast<Map>())
              {
                'ok': row['ok'],
                if (row['diary'] case final Map d) 'entry': entry(d),
                if (row['text'] != null) 'text': row['text'],
                if (row['ok'] != true) 'error': row['error'],
              },
          ],
          _ => data,
        };
        return (
          record: jsonEncode(data),
          content: jsonEncode(compact),
          diaries: diaries,
        );
      },
    );
  }

  ChatRow _allTime(ChatRow data) => {
    'visibleDiaries': data['visibleDiaries'],
    'uncategorizedDiaries': data['uncategorizedDiaries'],
    'months': {
      for (final row in (data['months'] as List).cast<Map>())
        row['month']: row['diaries'],
    },
    'olderDiaries': data['olderDiaries'],
    'futureDiaries': data['futureDiaries'],
    'categories': {
      for (final row in (data['categories'] as List).cast<Map>())
        if (row['categoryName'] != null) row['categoryName']: row['diaries'],
    },
    'moods': (data['moods'] as Map)['distribution'],
    for (final key in ['firstDiaryTime', 'lastDiaryTime'])
      if (data[key] case final String time) key: isoLocal(DateTime.parse(time)),
  };

  Future<ChatRow> _period(int requested) async {
    final months = requested.clamp(statsMonths.min, statsMonths.max);
    final now = context.now().toLocal();
    final start = DateTime(now.year, now.month + 1 - months);
    final end = DateTime(now.year, now.month + 1);
    final names = await categoryNames(context.categories);
    final rows = await context.diaries.visibleStatsEntries(start, end);
    String date(DateTime t) => t.toLocal().toIso8601String().substring(0, 10);
    final counts = {
      for (var i = 0; i < months; i++)
        monthKey(DateTime(now.year, now.month - i)): 0,
    };
    final categories = <String, int>{}, moods = <String, int>{};
    var uncategorized = 0;
    for (final row in rows) {
      counts.update(monthKey(row.time.toLocal()), (n) => n + 1);
      final category = names[row.categoryId];
      if (category == null) {
        uncategorized++;
      } else {
        categories.update(category, (n) => n + 1, ifAbsent: () => 1);
      }
      moods.update(row.mood?.name ?? 'unset', (n) => n + 1, ifAbsent: () => 1);
    }
    return {
      'start': date(start),
      'end': date(end.subtract(const Duration(microseconds: 1))),
      'visibleDiaries': rows.length,
      'months': counts,
      'categories': categories,
      'uncategorizedDiaries': uncategorized,
      'moods': moods,
      if (rows.isNotEmpty) ...{
        'first': isoLocal(rows.first.time),
        'last': isoLocal(rows.last.time),
      },
    };
  }
}
