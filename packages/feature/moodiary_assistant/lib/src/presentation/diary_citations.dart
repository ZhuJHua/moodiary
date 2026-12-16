import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';

class DesktopDiaryScope extends InheritedWidget {
  const DesktopDiaryScope({
    super.key,
    required this.open,
    required super.child,
  });
  final ValueChanged<String> open;
  @override
  bool updateShouldNotify(DesktopDiaryScope oldWidget) =>
      open != oldWidget.open;
}

class DiaryCitations extends ConsumerStatefulWidget {
  final List<String> ids;
  final bool raised;
  final VoidCallback? onRemove;

  const DiaryCitations({
    super.key,
    required this.ids,
    this.raised = false,
    this.onRemove,
  });

  @override
  ConsumerState<DiaryCitations> createState() => _DiaryCitationsState();
}

class _DiaryCitationsState extends ConsumerState<DiaryCitations> {
  final Map<String, Diary?> _diaries = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DiaryCitations oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ids.any((id) => !_diaries.containsKey(id))) _load();
  }

  Future<void> _load() async {
    final repo = ref.read(diaryRepositoryProvider);
    final missing = [
      for (final id in widget.ids)
        if (!_diaries.containsKey(id)) id,
    ];
    final found = await Future.wait(missing.map(repo.getDiaryByBusinessId));
    if (!mounted) return;
    setState(() {
      for (final (i, id) in missing.indexed) {
        _diaries[id] = found[i];
      }
    });
  }

  Widget _card(String id, {double? width}) {
    final diary = _diaries[id];
    final state = !_diaries.containsKey(id)
        ? DiaryCitationState.loading
        : diary == null
        ? DiaryCitationState.missing
        : diary.show
        ? DiaryCitationState.ready
        : DiaryCitationState.recycled;
    final desktop = context
        .dependOnInheritedWidgetOfExactType<DesktopDiaryScope>();
    return DiaryCitationCard(
      state: state,
      time: diary?.time,
      preview: diary == null
          ? ''
          : diarySnippet(diary.contentText, maxChars: 48),
      mood: diary?.mood,
      weatherIcon: diary?.weather?.icon,
      width: width,
      color: widget.raised ? context.theme.colors.fill : null,
      onRemove: widget.onRemove,
      onTap: desktop == null
          ? () => DiaryRoute(diaryId: id).push(context)
          : () => desktop.open(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ids = widget.ids;
    if (ids.isEmpty) return const SizedBox.shrink();
    if (ids.length == 1) return _card(ids.single);

    return SingleChildScrollView(
      scrollDirection: .horizontal,
      clipBehavior: .none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: .stretch,
          children: [
            for (final (i, id) in ids.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _card(
                id,
                width: context.theme.density.mode == .pointer ? 179 : 148,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
