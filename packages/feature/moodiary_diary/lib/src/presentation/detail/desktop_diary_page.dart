import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';

import '../workspace/desktop_editor_pane.dart';
import 'diary_edit_session.dart';
import 'diary_editor_view.dart';
import 'diary_metadata_controller.dart';
import 'diary_metadata_pickers.dart';

class DesktopDiaryPage extends ConsumerStatefulWidget {
  const DesktopDiaryPage({
    super.key,
    this.diaryId,
    this.initialCategoryId,
    required this.onOpenDiary,
  });
  final String? diaryId;
  final String? initialCategoryId;
  final ValueChanged<String> onOpenDiary;

  @override
  ConsumerState<DesktopDiaryPage> createState() => _DesktopDiaryPageState();
}

class _DesktopDiaryPageState extends ConsumerState<DesktopDiaryPage> {
  late final DiaryEditSession _session;
  late final DiaryMetadataController _metadata;
  bool _focusedBeforeModal = false;
  final _editorController = MoodiaryEditorController();

  final _stats = DiaryEditorStats();

  @override
  void initState() {
    super.initState();

    _editorController.focusTarget.addListener(_onFocusTargetChanged);
    _session = DiaryEditSession(
      ProviderScope.containerOf(context, listen: false),
      diaryId: widget.diaryId,
      initialCategoryId: widget.initialCategoryId,
      editor: _editorController,
      shouldCount: _shouldCount,
    )..addListener(_changed);
    _metadata = DiaryMetadataController(_session);

    unawaited(_enterEdit());
  }

  Future<void> _enterEdit() async {
    if (await _session.enterEdit() && _session.active && _session.isDraft) {
      _editorController.focusWhenReady();
    }
  }

  void _changed() => setState(() {});

  @override
  void activate() {
    super.activate();
    _session.activate();
  }

  @override
  void deactivate() {
    _session.deactivate();
    super.deactivate();
  }

  @override
  void dispose() {
    _editorController.focusTarget.removeListener(_onFocusTargetChanged);
    _stats.dispose();
    _metadata.dispose();
    _session.dispose();
    _editorController.dispose();
    super.dispose();
  }

  bool get _isEditorFocused => _editorController.focusTarget.value == .editor;

  bool get _isTopRoute {
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final navigator = Navigator.maybeOf(context);
    return navigator == null ||
        ModalRoute.of(navigator.context)?.isCurrent != false;
  }

  bool _shouldCount() {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    final focused = _isEditorFocused;
    if (_isTopRoute && !focused) _focusedBeforeModal = false;
    return focused || _focusedBeforeModal;
  }

  void _onFocusTargetChanged() {
    if (_isEditorFocused) {
      _focusedBeforeModal = true;
    } else if (_session.active && _isTopRoute) {
      _focusedBeforeModal = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(categoryControllerProvider, (_, _) {});
    ref.listen(orderedPlacesProvider, (_, _) {});

    final editAsync = ref.watch(_session.provider);
    final diary = editAsync.value;
    final pick = DiaryMetadataPickers(context, ref, _metadata);
    return DesktopEditorPane(
      session: _session,
      metadata: _metadata,
      characterCount: _stats.characterCount,
      links: _stats.links,
      qweatherReady: watchQweatherReady(ref),
      onAddTag: diary == null ? null : pick.addTag,
      child: diary != null
          ? _body(diary)
          : editAsync.buildLoading(
              loading: () => const SizedBox.shrink(),
              data: _body,
            ),
    );
  }

  Future<void> _openLinkedDiary(String id) async {
    if (id == _session.id) return;
    final target = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(id);
    if (!mounted) return;
    if (target == null) {
      toast.error(message: context.l10n.diary.linkNotFound);
      return;
    }
    widget.onOpenDiary(id);
  }

  Widget _body(Diary diary) => DiaryEditorView(
    diary: diary,
    stats: _stats,
    metadata: _metadata,
    onOpenDiary: _openLinkedDiary,
    dateText: formatEditorDateTime(context, diary.time),
    compactHeader: true,
    showBottomToolbar: false,
  );
}
