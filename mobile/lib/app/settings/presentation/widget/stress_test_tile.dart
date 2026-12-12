import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';

class StressTestTile extends ConsumerStatefulWidget {
  final bool isFirst;
  final bool isLast;

  const StressTestTile({super.key, this.isFirst = false, this.isLast = false});

  @override
  ConsumerState<StressTestTile> createState() => _StressTestTileState();
}

class _StressTestTileState extends ConsumerState<StressTestTile> {
  static const _prefix = '『压测』';
  static final _stressIdPattern = RegExp(r'^stress-\d+-\d+$');
  static const _defaultTotal = 10000;
  static const _minTotal = 2;
  static const _maxTotal = 100000;
  static const _chunk = 500;
  static const _minLinks = 1;
  static const _maxLinks = 5;

  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return MListTile(
      isFirst: widget.isFirst,
      isLast: widget.isLast,
      leading: const Icon(LucideIcons.gauge),
      title: context.l10n.app.stressTitle,
      subtitle: context.l10n.app.stressSubtitle,
      trailing: _busy ? const MSpinner() : const Icon(LucideIcons.chevronRight),
      onTap: _busy ? null : _openMenu,
    );
  }

  Future<void> _openMenu() async {
    final action = await MAlert.show<String>(
      context,
      title: l10n.app.stressDialogTitle,
      message: l10n.app.stressDialogMessage(
        min: _minLinks,
        max: _maxLinks,
        prefix: _prefix,
      ),
      actions: [
        MAction(label: l10n.common.cancel, role: .cancel),
        MAction(label: l10n.app.stressClear, value: 'clear'),
        MAction(
          label: l10n.app.stressGenerate,
          role: .confirm,
          value: 'gen',
          isPrimary: true,
        ),
      ],
    );
    if (!mounted) return;
    if (action == 'clear') {
      await _clear();
      return;
    }
    if (action != 'gen') return;

    final input = await MAlert.prompt(
      context,
      title: l10n.app.stressCountTitle,
      initialValue: '$_defaultTotal',
      hintText: '$_minTotal–$_maxTotal',
      confirmLabel: l10n.app.stressGenerate,
      keyboardType: .number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: (value) {
        final total = int.tryParse(value);
        return (total == null || total < _minTotal || total > _maxTotal)
            ? l10n.app.stressCountRange(min: _minTotal, max: _maxTotal)
            : null;
      },
    );
    if (!mounted || input == null) return;
    await _generate(.parse(input));
  }

  Future<void> _generate(int total) async {
    setState(() => _busy = true);
    final rng = Random();
    final base = DateTime.now().microsecondsSinceEpoch;
    final now = DateTime.now();
    String idFor(int i) => 'stress-$base-$i';
    final repository = ref.read(diaryRepositoryProvider);
    final progress = _showProgress(l10n.app.stressGenerating, total);
    var ok = true;
    try {
      for (var start = 0; start < total; start += _chunk) {
        final end = min(start + _chunk, total);
        final batch = <Diary>[
          for (var i = start; i < end; i++)
            _makeDiary(i, total, idFor, rng, now),
        ];
        await repository.insertDiaries(batch);
        _updateProgress(progress, end, total);
        await Future<void>.delayed(.zero); // 让进度条刷新
      }
    } catch (e, s) {
      ok = false;
      logger.e('生成压测数据失败', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.app.stressGenerateFailed);
    } finally {
      progress.close();
      if (mounted) setState(() => _busy = false);
    }
    if (ok && mounted) {
      toast.success(message: l10n.app.stressGenerated(count: total));
    }
  }

  Diary _makeDiary(
    int i,
    int total,
    String Function(int) idFor,
    Random rng,
    DateTime now,
  ) {
    // 目标数不能超过可选对象数(total-1),否则小数量时凑不满死循环。
    final k = min(
      _minLinks + rng.nextInt(_maxLinks - _minLinks + 1),
      total - 1,
    );
    final targets = <String>{};
    while (targets.length < k) {
      final t = rng.nextInt(total);
      if (t != i) targets.add(idFor(t));
    }
    final content = jsonEncode(
      TiptapContent.newDoc([
        {
          'type': 'heading',
          'attrs': {'level': 1},
          'content': [
            {'type': 'text', 'text': '$_prefix#$i'},
          ],
        },
        {
          'type': 'paragraph',
          'content': [
            for (final t in targets)
              {
                'type': 'diaryLink',
                'attrs': {'id': t, 'label': '链接'},
              },
          ],
        },
      ]),
    );
    final time = now.subtract(
      Duration(days: rng.nextInt(730), minutes: rng.nextInt(1440)),
    );
    return Diary(
      id: idFor(i),
      content: content,
      contentText: TiptapContent.parse(content).plainText,
      time: time,
      lastModified: time,
      show: true,
      mood: DiaryMood.fromScore(rng.nextInt(DiaryMood.values.length + 1) + 1),
      imageName: const [],
      audioName: const [],
      videoName: const [],
      type: DiaryType.tiptap.value,
    );
  }

  Future<void> _clear() async {
    setState(() => _busy = true);
    final repository = ref.read(diaryRepositoryProvider);
    MProgressHandle<void>? progress;
    var count = 0;
    try {
      final all = await repository.getAllDiaries();
      final ids = [
        for (final d in all)
          if (_stressIdPattern.hasMatch(d.id)) d.id,
      ];
      count = ids.length;
      if (ids.isEmpty) {
        if (mounted) toast.info(message: l10n.app.stressEmpty);
        return;
      }
      if (mounted) {
        progress = _showProgress(l10n.app.stressClearing, ids.length);
      }
      for (var start = 0; start < ids.length; start += _chunk) {
        final end = min(start + _chunk, ids.length);
        await repository.deleteDiariesByIds(ids.sublist(start, end));
        if (progress != null) _updateProgress(progress, end, ids.length);
        await Future<void>.delayed(.zero);
      }
    } catch (e, s) {
      logger.e('清除压测数据失败', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.app.stressClearFailed);
      return;
    } finally {
      progress?.close();
      if (mounted) setState(() => _busy = false);
    }
    if (mounted && count > 0) {
      toast.success(message: l10n.app.stressCleared(count: count));
    }
  }

  MProgressHandle<void> _showProgress(String title, int total) =>
      MAlert.progress<void>(context, title: title, label: '0%  (0/$total)');

  void _updateProgress(MProgressHandle<void> progress, int done, int total) {
    final fraction = done / total;
    progress.update(
      value: fraction,
      label: '${(fraction * 100).round()}%  ($done/$total)',
    );
  }
}
