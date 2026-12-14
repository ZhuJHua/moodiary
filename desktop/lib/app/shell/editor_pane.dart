import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_desktop/app/window/image_transfer.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'desktop_dates.dart';

class EditorPane extends ConsumerStatefulWidget {
  const EditorPane({
    super.key,
    required this.diary,
    required this.controller,
    required this.editing,
    required this.child,
    this.saveStatus = 'idle',
    this.lastSavedAt,
    this.characterCount,
    this.onPickDate,
    this.onPickCategory,
    this.onAddTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onPickPlace,
    this.onClearPosition,
  });

  factory EditorPane.fromPaneData(
    DiaryPaneData data, {
    Key? key,
    required Widget child,
  }) => EditorPane(
    key: key,
    diary: data.diary,
    controller: data.controller,
    editing: data.editing,
    saveStatus: data.saveStatus,
    lastSavedAt: data.lastSavedAt,
    characterCount: data.characterCount,
    onPickDate: data.onPickDate,
    onPickCategory: data.onPickCategory,
    onAddTag: data.onAddTag,
    onChangeMood: data.onChangeMood,
    onChangeWeather: data.onChangeWeather,
    onClearWeather: data.onClearWeather,
    onPickPlace: data.onPickPlace,
    onClearPosition: data.onClearPosition,
    child: child,
  );

  final Diary? diary;
  final MoodiaryEditorController controller;
  final bool editing;
  final Widget child;
  final String saveStatus;
  final DateTime? lastSavedAt;
  final ValueListenable<int?>? characterCount;
  final ValueChanged<BuildContext>? onPickDate;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<DiaryMood?>? onChangeMood;
  final ValueChanged<String>? onChangeWeather;
  final VoidCallback? onClearWeather;
  final ValueChanged<String>? onPickPlace;
  final VoidCallback? onClearPosition;

  @override
  ConsumerState<EditorPane> createState() => _EditorPaneState();
}

class _EditorPaneState extends ConsumerState<EditorPane> {
  @override
  void initState() {
    super.initState();
    widget.controller.pasteImages = _paste;
  }

  @override
  void didUpdateWidget(EditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.pasteImages = null;
      widget.controller.pasteImages = _paste;
    }
  }

  @override
  void dispose() {
    widget.controller.pasteImages = null;
    super.dispose();
  }

  Future<bool> _paste() => pasteDesktopImage(
    insertFiles: _insert,
    insertPng: (data) async {
      if (mounted && widget.editing) await widget.controller.insertPng(data);
    },
  );

  Future<bool> _insert(List<String> paths) async {
    var accepted = false;
    for (final path in paths) {
      if (!mounted || !widget.editing) break;
      if (!NativeFilePicker.imageExtensions.contains(
        path.split('.').last.toLowerCase(),
      )) {
        continue;
      }
      accepted = true;
      try {
        final name = await MediaManager.saveImage(
          XFile(path),
          decoder: ref.read(heifDecoderProvider),
        );
        if (!mounted || !widget.editing) break;
        if (name == null) {
          toast.error(message: context.l10n.editor.toolbar.insertFailed);
          continue;
        }
        await widget.controller.exec(.insertImage, {'name': name});
      } catch (error, stack) {
        logger.e('Insert image failed', error: error, stackTrace: stack);
        if (mounted) {
          toast.error(message: context.l10n.editor.toolbar.insertFailed);
        }
      }
    }
    return accepted;
  }

  Future<void> _pickImages() async {
    if (!widget.editing) return;
    final files = await widget.controller.withInputSuspended(
      () => ref.read(filePickerProvider).pickImages(context),
    );
    if (!mounted || !widget.editing || files.isEmpty) return;
    await _insert([for (final file in files) file.path]);
  }

  Future<void> _recordAudio() async {
    if (!widget.editing) return;
    await widget.controller.pauseMedia();
    if (!mounted) return;
    final result = await widget.controller.withInputSuspended(
      () => MSheet.show<RecordSaveResult>(
        context,
        builder: (_) => const RecordSheet(),
      ),
    );
    if (result == null || !mounted || !widget.editing) return;
    await widget.controller.exec(.insertAudio, {
      'name': result.fileName,
      'displayName': result.name,
    });
  }

  @override
  Widget build(BuildContext context) => MetadataSplit(
    metadata: _DetailsPane(
      diary: widget.diary,
      editing: widget.editing,
      characterCount: widget.characterCount,
      onPickDate: widget.onPickDate,
      onPickCategory: widget.onPickCategory,
      onAddTag: widget.onAddTag,
      onChangeMood: widget.onChangeMood,
      onChangeWeather: widget.onChangeWeather,
      onClearWeather: widget.onClearWeather,
      onPickPlace: widget.onPickPlace,
      onClearPosition: widget.onClearPosition,
    ),
    child: ColoredBox(
      color: context.theme.colors.background,
      child: ImageDropRegion(
        onFiles: widget.editing && TickerMode.valuesOf(context).enabled
            ? _insert
            : null,
        child: Column(
          children: [
            _EditorFormattingToolbar(
              controller: widget.controller,
              editing: widget.editing,
              saveStatus: widget.saveStatus,
              lastSavedAt: widget.lastSavedAt,
              onInsertImage: _pickImages,
              onRecordAudio: _recordAudio,
            ),
            // No padding here: the editor insets its own scrolling content
            // (16 / 12), which lines text up with the toolbar icons.
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: SizedBox.expand(child: widget.child),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EditorFormattingToolbar extends StatelessWidget {
  const _EditorFormattingToolbar({
    required this.controller,
    required this.editing,
    required this.saveStatus,
    required this.lastSavedAt,
    required this.onInsertImage,
    required this.onRecordAudio,
  });

  final MoodiaryEditorController controller;
  final bool editing;
  final String saveStatus;
  final DateTime? lastSavedAt;
  final VoidCallback onInsertImage;
  final VoidCallback onRecordAudio;

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(controller.exec(command, args));
  }

  Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 6),
    child: SizedBox(height: 16, child: MDivider.vertical(space: 1)),
  );

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final t = context.l10n;
    final toolbar = t.editor.toolbar;
    final radius = BorderRadius.circular(MuiRadius.forHeight(24));

    return ExcludeFocus(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ValueListenableBuilder<EditorState>(
                valueListenable: controller.state,
                builder: (context, state, _) {
                  final marksEnabled = editing && !state.inCodeBlock;

                  Widget button({
                    required String tooltip,
                    required bool active,
                    required VoidCallback? onPressed,
                    required Widget child,
                  }) {
                    final fg = onPressed == null
                        ? theme.disabledForeground
                        : active
                        ? colors.text
                        : colors.textMuted;
                    return MTooltip(
                      message: tooltip,
                      child: MInkWell(
                        enabled: onPressed != null,
                        onTap: onPressed,
                        borderRadius: radius,
                        backgroundColor: active
                            ? colors.selected
                            : MColors.transparent,
                        hoverColor: active ? colors.selected : colors.fill,
                        pressedColor: active
                            ? colors.selected
                            : colors.fillHover,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 24,
                            minHeight: 24,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            // Size to the 24 px control, not the 40 px bar.
                            child: Center(
                              heightFactor: 1,
                              child: IconTheme.merge(
                                data: IconThemeData(size: 16, color: fg),
                                child: DefaultTextStyle(
                                  style: typography.bodySmall.withColor(fg),
                                  child: child,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  Widget textMark(
                    String glyph, {
                    bool emphasized = false,
                    FontStyle? fontStyle,
                    TextDecoration? decoration,
                  }) => Builder(
                    builder: (context) {
                      final role = emphasized
                          ? typography.bodySmall.emphasized
                          : typography.bodySmall;
                      return Text(
                        glyph,
                        style: role
                            .withColor(
                              IconTheme.of(context).color ?? colors.textMuted,
                            )
                            .copyWith(
                              height: 1,
                              fontStyle: fontStyle,
                              decoration: decoration,
                            ),
                      );
                    },
                  );

                  return Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: [
                              button(
                                tooltip: toolbar.bold,
                                active: state.has(.bold),
                                onPressed: marksEnabled
                                    ? () => _exec(.toggleBold)
                                    : null,
                                child: textMark('B', emphasized: true),
                              ),
                              button(
                                tooltip: toolbar.italic,
                                active: state.has(.italic),
                                onPressed: marksEnabled
                                    ? () => _exec(.toggleItalic)
                                    : null,
                                child: textMark(
                                  'I',
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                              button(
                                tooltip: toolbar.underline,
                                active: state.has(.underline),
                                onPressed: marksEnabled
                                    ? () => _exec(.toggleUnderline)
                                    : null,
                                child: textMark(
                                  'U',
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              _divider(),
                              button(
                                tooltip: t.desktop.heading1,
                                active: state.block == .heading1,
                                onPressed: editing
                                    ? () => state.block == .heading1
                                          ? _exec(.setParagraph)
                                          : _exec(.setHeading, {'level': 1})
                                    : null,
                                child: textMark('H1', emphasized: true),
                              ),
                              button(
                                tooltip: t.desktop.heading2,
                                active: state.block == .heading2,
                                onPressed: editing
                                    ? () => state.block == .heading2
                                          ? _exec(.setParagraph)
                                          : _exec(.setHeading, {'level': 2})
                                    : null,
                                child: textMark('H2', emphasized: true),
                              ),
                              button(
                                tooltip: toolbar.bulletList,
                                active: state.list == .bullet,
                                onPressed: editing
                                    ? () => _exec(.toggleBulletList)
                                    : null,
                                child: const Icon(LucideIcons.list),
                              ),
                              button(
                                tooltip: toolbar.task,
                                active: state.list == .task,
                                onPressed: editing
                                    ? () => _exec(.toggleTaskList)
                                    : null,
                                child: const Icon(LucideIcons.listTodo),
                              ),
                              button(
                                tooltip: toolbar.quote,
                                active: state.block == .blockquote,
                                onPressed: editing
                                    ? () => _exec(.toggleBlockquote)
                                    : null,
                                child: const Icon(LucideIcons.textQuote),
                              ),
                              _divider(),
                              button(
                                tooltip: toolbar.image,
                                active: false,
                                onPressed: editing ? onInsertImage : null,
                                child: const Icon(LucideIcons.image),
                              ),
                              button(
                                tooltip: toolbar.record,
                                active: false,
                                onPressed: editing ? onRecordAudio : null,
                                child: const Icon(LucideIcons.mic),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SaveStatusLabel(
                        status: saveStatus,
                        savedAt: lastSavedAt,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const MDivider(),
        ],
      ),
    );
  }
}

class _SaveStatusLabel extends StatelessWidget {
  const _SaveStatusLabel({required this.status, required this.savedAt});

  final String status;
  final DateTime? savedAt;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final typography = context.theme.typography;
    switch (status) {
      case 'saving':
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            const MSpinner(size: MSpinner.xs),
            Text(t.diary.saving, style: typography.bodySmall.textMuted),
          ],
        );
      case 'failed':
        return Text(t.diary.unsaved, style: typography.bodySmall.dangerText);
      default:
        final at = savedAt;
        if (at == null) return const SizedBox.shrink();
        return Text(
          t.desktop.savedAt(time: formatDesktopClock(at)),
          style: typography.bodySmall.textMuted.tabular,
        );
    }
  }
}

class MetadataSplit extends ConsumerWidget {
  const MetadataSplit({super.key, required this.child, required this.metadata});
  final Widget child, metadata;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const visible = MoodiaryKVs.desktopMetadataVisible;
    const stored = MoodiaryKVs.desktopMetadataWidth;
    final show = ref.watch(kvValueProvider(visible));
    final preferred = ref.watch(kvValueProvider(stored));
    return MDockedPane(
      side: MDockedPaneSide.end,
      width: preferred,
      defaultWidth: MDockedPane.defaultPaneWidth,
      collapsed: !show,
      resizable: true,
      semanticLabel: context.l10n.desktop.detailsPane,
      onWidthChanged: stored.set,
      pane: metadata,
      child: child,
    );
  }
}

typedef _AttachmentEntry = ({String kind, String name});

class _DetailsPane extends ConsumerWidget {
  const _DetailsPane({
    required this.diary,
    required this.editing,
    this.characterCount,
    this.onPickDate,
    this.onPickCategory,
    this.onAddTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onPickPlace,
    this.onClearPosition,
  });

  final Diary? diary;
  final bool editing;
  final ValueListenable<int?>? characterCount;
  final ValueChanged<BuildContext>? onPickDate;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<DiaryMood?>? onChangeMood;
  final ValueChanged<String>? onChangeWeather;
  final VoidCallback? onClearWeather;
  final ValueChanged<String>? onPickPlace;
  final VoidCallback? onClearPosition;

  Future<void> _pickMood(BuildContext anchor, Diary d) async {
    final t = anchor.l10n;
    const clearValue = '__clear__';
    final picked = await MMenu.show<Object?>(
      anchor,
      alignEnd: true,
      selected: d.mood,
      entries: [
        for (final mood in DiaryMood.values)
          MMenuEntry<Object?>(value: mood, label: mood.label(anchor)),
        if (d.mood != null) ...[
          const MMenuDivider(),
          MMenuEntry<Object?>(
            value: clearValue,
            label: t.editor.meta.moodClear,
          ),
        ],
      ],
    );
    if (picked == clearValue) {
      onChangeMood?.call(null);
    } else if (picked is DiaryMood) {
      onChangeMood?.call(picked);
    }
  }

  Future<void> _pickWeather(BuildContext anchor, Diary d) async {
    final t = anchor.l10n;
    const clearValue = '__clear__';
    final picked = await MMenu.show<String>(
      anchor,
      alignEnd: true,
      selected: d.weather?.icon,
      entries: [
        for (final weather in ManualWeather.values)
          MMenuEntry<String>(value: weather.code, label: weather.label(anchor)),
        if (d.weather != null) ...[
          const MMenuDivider(),
          MMenuEntry<String>(value: clearValue, label: t.diary.weatherClear),
        ],
      ],
    );
    if (picked == clearValue) {
      onClearWeather?.call();
    } else if (picked != null) {
      onChangeWeather?.call(picked);
    }
  }

  Future<void> _pickPlace(
    BuildContext anchor,
    Diary d,
    List<Place> places,
  ) async {
    final t = anchor.l10n;
    const clearValue = '__clear__';
    final picked = await MMenu.show<String>(
      anchor,
      alignEnd: true,
      selected: d.placeId,
      entries: [
        for (final place in places)
          MMenuEntry<String>(value: place.id, label: place.name),
        if (d.placeId != null) ...[
          const MMenuDivider(),
          MMenuEntry<String>(value: clearValue, label: t.diary.positionClear),
        ],
      ],
    );
    if (picked == clearValue) {
      onClearPosition?.call();
    } else if (picked != null) {
      onPickPlace?.call(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = diary;
    if (d == null) return const SizedBox.shrink();
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final references = ref.watch(
      diaryMetaReferencesProvider(categoryId: d.categoryId, placeId: d.placeId),
    );
    final tagsMap = ref.watch(tagsByIdProvider).value ?? const <String, Tag>{};
    final tags = resolveTagNames(d.tagIds, tagsMap);
    final attachments = <_AttachmentEntry>[
      for (final name in d.imageName) (kind: 'image', name: name),
      for (final name in d.videoName) (kind: 'video', name: name),
      for (final name in d.audioName) (kind: 'audio', name: name),
      for (final name in d.fileName) (kind: 'file', name: name),
    ];

    Widget row({
      required String label,
      required Widget value,
      void Function(BuildContext anchor)? onTap,
    }) {
      final interactive = editing && onTap != null;
      return Builder(
        builder: (anchor) => MInkWell(
          enabled: interactive,
          onTap: interactive ? () => onTap(anchor) : null,
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
          backgroundColor: MColors.transparent,
          hoverColor: colors.fill,
          pressedColor: colors.fillHover,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(label, style: typography.bodyMedium.textMuted),
                  ),
                  Expanded(child: value),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget emptyDash() => Text('—', style: typography.bodyMedium.textMuted);

    final fallbackWords = d.contentText.replaceAll(RegExp(r'\s+'), '').length;
    Widget wordCountText(int count) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Text(
        t.diary.wordCount(count: count),
        style: typography.bodySmall.textMuted.tabular,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                t.desktop.detailsTitle,
                style: typography.bodyMedium.emphasized.text,
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    row(
                      label: t.editor.meta.mood,
                      onTap: onChangeMood == null
                          ? null
                          : (a) => unawaited(_pickMood(a, d)),
                      value: d.mood == null
                          ? emptyDash()
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: d.mood!.colorOf(context),
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    d.mood!.label(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: typography.bodyMedium.text,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    row(
                      label: t.editor.meta.weather,
                      onTap: onChangeWeather == null
                          ? null
                          : (a) => unawaited(_pickWeather(a, d)),
                      value: d.weather == null
                          ? emptyDash()
                          : Text(
                              d.weather!.displayText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text,
                            ),
                    ),
                    row(
                      label: t.diary.mapPlaces,
                      onTap:
                          onPickPlace == null ||
                              (references.places.isEmpty && d.placeId == null)
                          ? null
                          : (a) =>
                                unawaited(_pickPlace(a, d, references.places)),
                      value: references.place == null
                          ? emptyDash()
                          : Text(
                              references.place!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text,
                            ),
                    ),
                    row(
                      label: t.common.category,
                      onTap: onPickCategory == null
                          ? null
                          : (_) => onPickCategory!(),
                      value: references.category == null
                          ? emptyDash()
                          : Text(
                              references.category!.categoryName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.bodyMedium.text,
                            ),
                    ),
                    row(
                      label: t.diary.tags,
                      onTap: onAddTag == null ? null : (_) => onAddTag!(),
                      value: tags.isEmpty
                          ? emptyDash()
                          : Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final tag in tags)
                                  DecoratedBox(
                                    decoration: MuiShape.decoration(
                                      color: colors.fill,
                                      borderRadius: BorderRadius.circular(
                                        MuiRadius.forHeight(20),
                                      ),
                                    ),
                                    child: SizedBox(
                                      height: 20,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        child: Center(
                                          widthFactor: 1,
                                          child: Text(
                                            tag.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                typography.labelSmall.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    row(
                      label: t.desktop.dateLabel,
                      onTap: onPickDate,
                      value: Text(
                        formatDesktopDateTime(context, d.time),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: typography.bodyMedium.text,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.editor.toolbar.attachment,
                              style: typography.bodySmall.textMuted,
                            ),
                          ),
                          Text(
                            '${attachments.length}',
                            style: typography.bodySmall.textMuted.tabular,
                          ),
                        ],
                      ),
                    ),
                    if (attachments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _AttachmentGrid(
                          attachments: attachments,
                          allImages: d.imageName,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (characterCount case final listenable?)
          ValueListenableBuilder<int?>(
            valueListenable: listenable,
            builder: (_, count, _) => wordCountText(count ?? fallbackWords),
          )
        else
          wordCountText(fallbackWords),
      ],
    );
  }
}

class _AttachmentGrid extends StatelessWidget {
  const _AttachmentGrid({required this.attachments, required this.allImages});

  final List<_AttachmentEntry> attachments;
  final List<String> allImages;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final radius = BorderRadius.circular(MuiRadius.forHeight(32));

    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: attachments.length,
      itemBuilder: (context, index) {
        final item = attachments[index];
        VoidCallback? onTap;
        Widget content;
        switch (item.kind) {
          case 'image':
            final path = AppFiles.getRealPath('image', item.name);
            final imageIndex = allImages.indexOf(item.name);
            onTap = () {
              final resolved = [
                for (final name in allImages)
                  AppFiles.getRealPath('image', name),
              ];
              unawaited(
                MImageBrowser.show(
                  context,
                  images: resolved,
                  initialIndex: imageIndex < 0 ? 0 : imageIndex,
                ),
              );
            };
            content = Image.file(
              File(path),
              fit: BoxFit.cover,
              cacheWidth: 160,
              errorBuilder: (_, _, _) =>
                  Icon(LucideIcons.image, size: 16, color: colors.textMuted),
            );
          case 'video':
            final thumb = AppFiles.getRealPath('thumbnail', item.name);
            onTap = () => unawaited(
              MVideoPlayerPage.showByName(context, name: item.name),
            );
            content = Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(thumb),
                  fit: BoxFit.cover,
                  cacheWidth: 160,
                  errorBuilder: (_, _, _) => Icon(
                    LucideIcons.video,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Icon(
                    LucideIcons.video,
                    size: 12,
                    color: colors.onMedia,
                  ),
                ),
              ],
            );
          case 'audio':
            content = Icon(LucideIcons.mic, size: 16, color: colors.textMuted);
          default:
            onTap = () => unawaited(AttachmentLauncher.open(item.name));
            content = Icon(
              LucideIcons.fileText,
              size: 16,
              color: colors.textMuted,
            );
        }

        return MInkWell(
          onTap: onTap,
          borderRadius: radius,
          backgroundColor: colors.fill,
          hoverColor: colors.fillHover,
          pressedColor: colors.fillPressed,
          child: MClip(
            borderRadius: radius,
            child: ColoredBox(
              color: colors.fill,
              child: Center(child: content),
            ),
          ),
        );
      },
    );
  }
}
