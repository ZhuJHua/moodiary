import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/src/application/diary_meta_references.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../place/place_editor.dart';
import 'diary_edit_session.dart';
import 'diary_metadata_controller.dart';
import 'diary_metadata_pickers.dart';

class DiaryEditorStats {
  final activeHeading = ValueNotifier(-1);
  final headings = ValueNotifier<List<({int level, String text})>>(const []);
  final characterCount = ValueNotifier<int?>(null);
  final links = ValueNotifier((incoming: 0, outgoing: 0));

  void seedCount(String text) {
    if (characterCount.value == null && text.length < 24 * 1024) {
      characterCount.value = TiptapContent.countCharacters(text);
    }
  }

  void dispose() {
    activeHeading.dispose();
    headings.dispose();
    characterCount.dispose();
    links.dispose();
  }
}

class DiaryEditorView extends ConsumerStatefulWidget {
  const DiaryEditorView({
    super.key,
    required this.diary,
    required this.metadata,
    required this.stats,
    required this.onOpenDiary,
    required this.dateText,
    this.compactHeader = false,
    this.showBottomToolbar = true,
  });
  final Diary diary;
  final DiaryMetadataController metadata;
  final DiaryEditorStats stats;
  final ValueChanged<String> onOpenDiary;
  final String dateText;
  final bool compactHeader;
  final bool showBottomToolbar;

  @override
  ConsumerState<DiaryEditorView> createState() => _DiaryEditorViewState();
}

class _DiaryEditorViewState extends ConsumerState<DiaryEditorView> {
  DiaryEditSession get _session => widget.metadata.session;
  List<Diary> _outLinks = const [];
  List<Diary> _inLinks = const [];
  StreamSubscription<DiaryEvent>? _linksSub;
  Timer? _linksDebounce;
  int _linksToken = 0;
  String? _linksFor;
  bool _wasEditing = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
    _linksSub = ref.read(diaryRepositoryProvider).diaryEvents.listen((event) {
      // The desktop editor lists links while it is being edited.
      if (!_session.editing || widget.compactHeader) {
        _linksDebounce?.cancel();
        _linksDebounce = Timer(const Duration(milliseconds: 400), _loadLinks);
      }
    });
  }

  void _subscribe() {
    widget.metadata.fix.addListener(_refresh);
    _session.addListener(_sessionChanged);
    if (_session.editing) _scheduleAutoFill();
  }

  void _refresh() => setState(() {});

  void _sessionChanged() {
    if (!_session.editing) return;
    if (!_wasEditing) {
      _scheduleAutoFill();
    } else if (_session.saveStatus == .saved) {
      unawaited(widget.metadata.maybeAutoFill(Localizations.localeOf(context)));
    }
  }

  void _scheduleAutoFill() {
    if (!_session.isDraft) return;
    final active = _session.editingCheck();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && active()) {
        unawaited(
          widget.metadata.maybeAutoFill(Localizations.localeOf(context)),
        );
      }
    });
  }

  @override
  void didUpdateWidget(DiaryEditorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metadata != widget.metadata) {
      oldWidget.metadata.fix.removeListener(_refresh);
      oldWidget.metadata.session.removeListener(_sessionChanged);
      _subscribe();
    }
  }

  @override
  void dispose() {
    widget.metadata.fix.removeListener(_refresh);
    _session.removeListener(_sessionChanged);
    _linksDebounce?.cancel();
    _linksSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diary = widget.diary;
    if (_wasEditing && !_session.editing && _linksFor == diary.id) {
      unawaited(_loadLinks());
    }
    if ((!_session.editing && !_session.entering) || widget.compactHeader) {
      _ensureLinksLoaded(diary.id);
    }
    if (widget.compactHeader && !_wasEditing) {
      widget.stats.seedCount(diary.contentText);
    }
    _wasEditing = _session.editing;
    _session.noteContent(diary.content);
    final tags = diary.tagIds.isEmpty
        ? const <({String id, String name})>[]
        : resolveTagNames(
            diary.tagIds,
            ref.watch(tagsByIdProvider).value ?? const {},
          );
    final references = ref.watch(
      diaryMetaReferencesProvider(
        categoryId: diary.categoryId,
        placeId: diary.placeId,
      ),
    );
    final pick = DiaryMetadataPickers(context, ref, widget.metadata);
    return EditorBody(
      key: const ValueKey('diary-editor'),
      diaryId: diary.id,
      type: .fromValue(diary.type),
      initialContent: diary.content,
      initialContentText: diary.contentText,
      onMetadataChanged: (metadata) {
        if (!mounted) return;
        final List<({int level, String text})> headings =
            DiaryType.fromValue(diary.type) == .richText
            ? const []
            : metadata.headings;
        if (!listEquals(widget.stats.headings.value, headings)) {
          widget.stats.headings.value = headings;
        }
        widget.stats.characterCount.value = metadata.contentTextCharacterCount;
      },
      editable: _session.editing,
      onChanged: _session.changeContent,
      editorController: _session.editor,
      onActiveHeadingChanged: (i) => widget.stats.activeHeading.value = i,
      onOpenDiaryLink: widget.onOpenDiary,
      metaJson: _metaJson(diary, references, [
        for (final tag in tags) tag.name,
      ]),
      metaReady: references.ready,
      linksJson: _linksJson(),
      onPickDate: (anchor) => pick.pickDate(diary, anchor),
      onPickTime: (anchor) => pick.pickTime(diary, anchor),
      onPickCategory: () => pick.pickCategory(diary),
      onAddTag: pick.addTag,
      onRemoveTag: (index) {
        if (index >= 0 && index < tags.length) {
          widget.metadata.removeTag(tags[index].name);
        }
      },
      onChangeMood: _onChangeMoodName,
      onChangeWeather: pick.changeWeather,
      onClearWeather: () => widget.metadata.changeWeather(null),
      onFetchWeather: pick.fetchWeather,
      onFetchPosition: pick.fetchPosition,
      onLocateForPlaces: widget.metadata.locateForPlaces,
      onPickPlace: widget.metadata.pickPlace,
      onNewPlace: pick.newPlace,
      onManagePlaces: () => _session.editor.withInputSuspended(
        () => const PlaceManagerRoute().push<void>(context),
      ),
      onClearPosition: () => widget.metadata.changePlace(null),
      onOpenGraph: () => _session.editor.withInputSuspended(
        () => DiaryGraphRoute(diaryId: diary.id).push<void>(context),
      ),
      showBottomToolbar: widget.showBottomToolbar,
      compactHeader: widget.compactHeader,
    );
  }

  void _onChangeMoodName(String name) {
    final mood = DiaryMood.fromName(name);
    if (mood == null && name.isNotEmpty) return;
    widget.metadata.changeMood(mood);
  }

  String _metaJson(
    Diary diary,
    DiaryMetaReferences references,
    List<String> tagNames,
  ) {
    final weather = diary.weather;
    final categoryLabel = references.category?.categoryName;
    final qweatherReady = watchQweatherReady(ref);
    final places = references.places;
    final place = references.place;
    final fix = widget.metadata.fix.value;
    final placeRows = [
      for (final p in places)
        (
          place: p,
          meters: fix == null
              ? null
              : distanceMeters(
                  fix.latitude,
                  fix.longitude,
                  p.latitude,
                  p.longitude,
                ),
        ),
    ];
    if (fix != null) {
      placeRows.sort((a, b) => a.meters!.compareTo(b.meters!));
    }
    return jsonEncode({
      'dateText': widget.dateText,
      'subText': TimeFormat.weekdayTimeHms(diary.time),
      'mood': diary.mood?.name,
      'moods': [
        for (final mood in DiaryMood.values)
          {
            'value': mood.name,
            'label': mood.label(context),
            'color': _hexColor(mood.colorOf(context)),
            'onColor': _hexColor(mood.onColorOf(context)),
          },
      ],
      'category': categoryLabel,
      'weather': weather == null
          ? null
          : {'icon': weather.icon, 'text': weather.displayText},
      'weatherOptions': [
        for (final w in ManualWeather.values)
          {'code': w.code, 'label': w.label(context)},
      ],
      'weatherAutoLabel': qweatherReady ? context.l10n.diary.weatherAuto : null,
      'weatherClearLabel': context.l10n.diary.weatherClear,
      'position': place?.name,
      'positionId': place?.id,
      'places': [
        for (final row in placeRows)
          {
            'id': row.place.id,
            'name': row.place.name,
            'icon': row.place.icon ?? 'map-pin',
            'distance': row.meters == null
                ? null
                : formatDistance(context, row.meters!),
          },
      ],
      'positionAutoLabel': qweatherReady
          ? context.l10n.diary.positionAuto
          : null,
      'positionNewPlaceLabel': context.l10n.diary.positionNewPlace,
      'positionManageLabel': context.l10n.diary.positionManagePlaces,
      'positionClearLabel': context.l10n.diary.positionClear,
      'tags': tagNames,
      'deleteLabel': context.l10n.common.delete,
    });
  }

  static String _hexColor(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  String _linksJson() {
    Map<String, dynamic> item(Diary d) {
      final snippet = diarySnippet(d.contentText, maxChars: 48);
      final date = TimeFormat.longDate(d.time);
      return {
        'id': d.id,
        'title': snippet.isEmpty ? date : snippet,
        if (snippet.isNotEmpty) 'subtitle': date,
      };
    }

    return jsonEncode({
      'title': context.l10n.diary.graphLinks,
      'outgoingLabel': context.l10n.diary.graphOutgoing,
      'incomingLabel': context.l10n.diary.graphIncoming,
      'graphTip': context.l10n.diary.knowledgeGraph,
      'outgoing': [for (final d in _outLinks) item(d)],
      'incoming': [for (final d in _inLinks) item(d)],
    });
  }

  void _ensureLinksLoaded(String id) {
    if (_linksFor == id) return;
    _linksFor = id;
    unawaited(_loadLinks());
  }

  Future<void> _loadLinks() async {
    final id = _linksFor;
    if (id == null) return;
    final token = ++_linksToken;
    final repo = ref.read(diaryRepositoryProvider);
    final results = await Future.wait([
      repo.getForwardLinks(id),
      repo.getBacklinks(id),
    ]);
    if (!mounted || token != _linksToken) return;
    if (_outLinks.isEmpty &&
        _inLinks.isEmpty &&
        results[0].isEmpty &&
        results[1].isEmpty) {
      return;
    }
    setState(() {
      _outLinks = results[0];
      _inLinks = results[1];
      widget.stats.links.value = (
        incoming: _inLinks.length,
        outgoing: _outLinks.length,
      );
    });
  }
}
