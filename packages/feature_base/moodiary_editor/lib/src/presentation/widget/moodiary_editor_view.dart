import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../application/photo_imports.dart';
import '../../data/markdown_media.dart';
import '../../editor/editor_widget.dart';
import '../../toolbar/editor_state.dart';
import '../../toolbar/editor_toolbar_host.dart';
import '../../toolbar/insert_item.dart';
import 'record_sheet.dart';

class MoodiaryEditorView extends ConsumerStatefulWidget {
  /// Left out of the diary link suggestions.
  final String? diaryId;
  final String initialContent;
  final String? initialContentText;
  final ValueChanged<TiptapMetadata>? onMetadataChanged;
  final ValueChanged<String>? onChanged;
  final void Function(String content, String plainText)? onChangedWithText;

  final MoodiaryEditorController? controller;

  final ValueChanged<int>? onActiveHeadingChanged;

  final bool editable;

  final bool firstLineIndent;

  final double fontScale;

  final ValueChanged<String>? onOpenDiaryLink;

  final String? metaJson;
  final bool metaReady;
  final String? linksJson;
  final ValueChanged<BuildContext>? onPickDate;
  final ValueChanged<BuildContext>? onPickTime;
  final VoidCallback? onPickCategory;
  final VoidCallback? onAddTag;
  final ValueChanged<int>? onRemoveTag;
  final ValueChanged<String>? onChangeMood;
  final ValueChanged<String>? onChangeWeather;
  final VoidCallback? onClearWeather;
  final VoidCallback? onFetchWeather;
  final VoidCallback? onFetchPosition;
  final VoidCallback? onLocateForPlaces;
  final ValueChanged<String>? onPickPlace;
  final VoidCallback? onNewPlace;
  final VoidCallback? onManagePlaces;
  final VoidCallback? onClearPosition;
  final VoidCallback? onOpenGraph;

  final bool showBottomToolbar;
  final bool compactHeader;

  const MoodiaryEditorView({
    super.key,
    this.diaryId,
    required this.initialContent,
    this.initialContentText,
    this.onMetadataChanged,
    this.onChanged,
    this.onChangedWithText,
    this.controller,
    this.onActiveHeadingChanged,
    this.editable = true,
    this.firstLineIndent = false,
    this.fontScale = 1.0,
    this.onOpenDiaryLink,
    this.metaJson,
    this.metaReady = true,
    this.linksJson,
    this.onPickDate,
    this.onPickTime,
    this.onPickCategory,
    this.onAddTag,
    this.onRemoveTag,
    this.onChangeMood,
    this.onChangeWeather,
    this.onClearWeather,
    this.onFetchWeather,
    this.onFetchPosition,
    this.onLocateForPlaces,
    this.onPickPlace,
    this.onNewPlace,
    this.onManagePlaces,
    this.onClearPosition,
    this.onOpenGraph,
    this.showBottomToolbar = true,
    this.compactHeader = false,
  });

  @override
  ConsumerState<MoodiaryEditorView> createState() => _MoodiaryEditorViewState();
}

class _MoodiaryEditorViewState extends ConsumerState<MoodiaryEditorView> {
  late final _controller = widget.controller ?? MoodiaryEditorController();

  @override
  void initState() {
    super.initState();
    _controller.insertFile = _insertFile;
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    if (_controller.insertFile == _insertFile) _controller.insertFile = null;
    super.dispose();
  }

  Future<bool> _insertFile(InsertItem kind, String path) async {
    if (!mounted || !widget.editable) return false;
    final file = XFile(path);
    return switch (kind) {
      .video => _pickVideo(file),
      .audio => _pickAudioFile(file),
      .attachment => _pickAttachment(file),
      _ => throw ArgumentError.value(kind),
    };
  }

  void _enqueue(List<PhotoAsset> assets, [PhotoInsertion? target]) {
    final anchor = target ?? _controller.photoInsertion();
    if (anchor == null) return;
    final library = ref.read(photoLibraryProvider)!;
    final decoder = ref.read(heifDecoderProvider);
    _controller.photos.add(library, assets, anchor, (asset, path) async {
      final picked = XFile(path);
      if (!asset.isVideo) {
        return MediaManager.saveImage(picked, decoder: decoder);
      }
      final videos = await MediaManager.saveVideo(videoFileList: [picked]);
      return videos[path];
    });
  }

  Future<void> _captureOrVideo(InsertItem item, PhotoCamera camera) async {
    final target = _controller.photoInsertion();
    if (target == null) return;
    var assets = <PhotoAsset>[];
    try {
      await _controller.recording.pause(.capture);
      assets = await _controller.withInputSuspended(
        () async => !mounted
            ? []
            : item == .video
            ? await MobilePhotoPickerPage.pick(context, kind: .video)
            : [?await camera.capture(video: false)],
      );
    } finally {
      if (assets.isEmpty) target.dispose();
    }
    if (assets.isEmpty || !mounted) return;
    _enqueue(assets, target);
    _controller.panel.showKeyboard();
    await _controller.focus();
  }

  Future<void> _onInsertMedia(InsertItem item) async {
    try {
      if (item == .camera || item == .video) {
        if (ref.read(photoCameraProvider) case final camera?) {
          await _captureOrVideo(item, camera);
          return;
        }
      }
      await _controller.withInputSuspended(() => _insertMedia(item));
    } catch (e, s) {
      logger.e('insert ${item.name} failed', error: e, stackTrace: s);
      if (mounted) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
      }
    }
  }

  Future<void> _insertMedia(InsertItem item) async {
    switch (item) {
      case .gallery:
        final valid = _controller.insertionGuard();
        final files = await ref.read(filePickerProvider).pickImages(context);
        if (valid()) await _insertImages(files);
      case .video:
        await _pickVideo();
      case .record:
        await _recordAudio();
      case .audio:
        await _pickAudioFile();
      case .attachment:
        await _pickAttachment();
      default:
    }
  }

  Future<void> _insertImages(List<XFile> files) async {
    final sameDocument = _controller.insertionGuard(checkRevision: false);
    for (final file in files) {
      if (!mounted || !sameDocument()) return;
      final valid = _controller.insertionGuard();
      final name = await MediaManager.saveImage(
        file,
        decoder: ref.read(heifDecoderProvider),
      );
      if (!mounted || !valid()) return;
      if (name == null) continue;
      await _controller.exec(.insertImage, {'name': name});
    }
  }

  Future<bool> _pickAttachment([XFile? dropped]) async {
    final valid = _controller.insertionGuard();
    final file = dropped ?? await ref.read(filePickerProvider).pickFile();
    if (file == null) return true;
    final saved = await MediaManager.saveAttachment(file);
    if (saved == null) {
      if (mounted) {
        toast.error(message: context.l10n.editor.toolbar.attachmentFailed);
      }
      return valid();
    }
    if (!valid()) return false;
    await _controller.exec(.insertAttachment, {
      'name': saved.name,
      'displayName': saved.fileName,
      'mime': saved.mime,
      'size': saved.size,
    });
    return true;
  }

  Future<void> _openAttachment(String src, String name, String? mime) async {
    if (!await AttachmentLauncher.open(src, mime: mime) && mounted) {
      toast.error(message: context.l10n.common.openFailed);
    }
  }

  // Links are user content: never open javascript:, file: or intent:.
  static const _openableSchemes = {'http', 'https', 'mailto', 'tel', 'sms'};

  Future<void> _openUrl(String href) async {
    final uri = Uri.tryParse(href);
    final opened =
        uri != null &&
        _openableSchemes.contains(uri.scheme.toLowerCase()) &&
        await launchUrl(uri, mode: .externalApplication);
    if (!opened && mounted) {
      toast.error(message: context.l10n.common.openFailed);
    }
  }

  Future<String?> _saveDataUriImage(String dataUri, String fallbackName) async {
    final xfile = await _dataUriToTempFile(dataUri, fallbackName);
    if (xfile == null || !mounted) return null;
    final saved = await MediaManager.saveImages(
      decoder: ref.read(heifDecoderProvider),
      imageFileList: [xfile],
    );
    return saved[xfile.path];
  }

  Future<XFile?> _dataUriToTempFile(String dataUri, String fallbackName) async {
    final comma = dataUri.indexOf(',');
    if (comma < 0) return null;
    final mime = RegExp(r'data:([^;]+)').firstMatch(dataUri)?.group(1);
    final bytes = base64Decode(dataUri.substring(comma + 1));
    final ext = switch (mime) {
      'image/jpeg' => '.jpg',
      'image/png' => '.png',
      'image/webp' => '.webp',
      'image/gif' => '.gif',
      'image/heic' => '.heic',
      _ =>
        p.extension(fallbackName).isNotEmpty
            ? p.extension(fallbackName)
            : '.png',
    };
    final tmpName = 'upload-${uuidV7()}$ext';
    final tmpPath = AppFiles.getCachePath(tmpName);
    await File(tmpPath).writeAsBytes(bytes);
    return XFile(tmpPath);
  }

  Future<bool> _pickVideo([XFile? dropped]) async {
    final valid = _controller.insertionGuard();
    final file =
        dropped ??
        await ref
            .read(filePickerProvider)
            .pickFile(allowedExtensions: FileExtensions.videos);
    if (file == null || !FileExtensions.isVideo(file.name)) return true;
    final saved = await MediaManager.saveVideo(videoFileList: [file]);
    final name = saved[file.path];
    if (!valid()) return false;
    if (name != null) {
      await _controller.exec(.insertVideo, {'name': name});
    }
    return true;
  }

  Future<bool> _pickAudioFile([XFile? dropped]) async {
    final valid = _controller.insertionGuard();
    String? name;
    try {
      final file = dropped ?? await ref.read(filePickerProvider).pickAudio();
      if (file == null) return true;
      final ext = p.extension(file.path);
      name = 'audio-${uuidV7()}$ext';
      final path = AppFiles.getRealPath('audio', name);
      MediaHolds.add(.audio, name);
      await File(file.path).copy(path);
      final duration = await probeAudioDuration(path);
      if (duration == null) {
        await AppFiles.deleteFile(path);
        if (mounted) toast.error(message: context.l10n.editor.audioFileError);
        return valid();
      }
      if (!valid()) return false;
      final title = p.basenameWithoutExtension(file.path);
      await _controller.exec(.insertAudio, {
        'name': name,
        'displayName': title,
      });
      return true;
    } catch (_) {
      if (name != null) {
        await AppFiles.deleteFile(AppFiles.getRealPath('audio', name));
      }
      if (mounted) toast.error(message: context.l10n.editor.audioFileError);
      return valid();
    }
  }

  Future<void> _recordAudio() async {
    final valid = _controller.insertionGuard();
    await _controller.pauseMedia();
    if (!mounted) return;
    final result = await MSheet.show<RecordSaveResult>(
      context,
      builder: (_) => const RecordSheet(),
    );
    if (result == null || !valid()) return;
    await _controller.exec(.insertAudio, {
      'name': result.fileName,
      'displayName': result.name,
    });
  }

  void _previewImages(List<String> images, int index, List<Object> heroTags) {
    unawaited(_controller.pauseMedia());
    final resolved = [
      for (final src in images)
        isNetworkMedia(src) ? src : AppFiles.getRealPath('image', src),
    ];
    MImageBrowser.show(
      context,
      images: resolved,
      initialIndex: index,
      heroTags: heroTags,
    );
  }

  Future<Duration?> _openVideoFullscreen(String name, Duration position) async {
    unawaited(_controller.pauseMedia());
    Duration? exitAt;
    await MVideoPlayerPage.showByName(
      context,
      name: name,
      startAt: position,
      onExitAt: (d) => exitAt = d,
    );
    return exitAt;
  }

  Future<List<DiaryLinkCandidate>> _linkCandidates(String query) async {
    const limit = 12;
    final repository = ref.read(diaryRepositoryProvider);
    // One more, in case the open diary is among them.
    final hits = query.isEmpty
        ? [
            for (final diary in await repository.getDiaryByCategory(
              limit: limit + 1,
            ))
              (diary: diary, excerpt: null),
          ]
        : [
            for (final hit in await repository.searchDiaries(
              query: query,
              limit: limit + 1,
            ))
              (diary: hit.diary, excerpt: hit.excerpt),
          ];
    return [
      for (final hit
          in hits.where((hit) => hit.diary.id != widget.diaryId).take(limit))
        _candidate(hit.diary, query, hit.excerpt),
    ];
  }

  DiaryLinkCandidate _candidate(Diary diary, String query, String? excerpt) {
    final snippet = diarySnippet(diary.contentText, maxChars: 16);
    return (
      id: diary.id,
      label: snippet.isEmpty ? TimeFormat.isoDate(diary.time) : snippet,
      date: snippet.isEmpty ? null : TimeFormat.anchorDate(diary.time),
      excerpt:
          excerpt == null || snippet.toLowerCase().contains(query.toLowerCase())
          ? null
          : _hitExcerpt(excerpt),
    );
  }

  /// Starts close to the first hit, so that one line shows it.
  String? _hitExcerpt(String marked) {
    const lead = 6;
    final text = MediaMarkup.body(marked)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final hit = text.indexOf(searchHitStart);
    if (hit < 0) return null;
    final before = text.substring(0, hit).characters;
    return before.length <= lead
        ? text
        : '…${before.takeLast(lead)}${text.substring(hit)}';
  }

  Future<DiaryLinkPreview?> _linkPreview(String id) async {
    final diary = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(id);
    if (diary == null || !mounted) return null;
    final category = switch (diary.categoryId) {
      final id? =>
        await ref.read(categoryRepositoryProvider).getCategoryById(id),
      null => null,
    };
    return (
      text: diarySnippet(diary.contentText, maxChars: 90),
      date: TimeFormat.anchorDate(diary.time),
      category: category?.categoryName,
    );
  }

  @override
  Widget build(BuildContext context) {
    return EditorToolbarHost(
      library: ref.watch(photoLibraryProvider),
      onInsertPhotos: _enqueue,
      camera: ref.watch(photoCameraProvider),
      controller: _controller,
      editable: widget.editable,
      onInsertMedia: _onInsertMedia,
      showBottomToolbar: widget.showBottomToolbar,
      onRequestLinkPreview: _linkPreview,
      child: _buildEditor(),
    );
  }

  Widget _buildEditor() {
    final editorFont = ref.watch(
      appSettingsControllerProvider.select((settings) => settings.editorFont),
    );
    return MoodiaryEditor(
      controller: _controller,
      readOnly: !widget.editable,
      initialContent: widget.initialContent,
      initialContentText: widget.initialContentText,
      onMetadataChanged: widget.onMetadataChanged,
      onChanged: widget.onChanged,
      onChangedWithText: widget.onChangedWithText,
      onActiveHeadingChanged: widget.onActiveHeadingChanged,
      onUrlTap: _openUrl,
      onAttachmentTap: _openAttachment,
      onImageTap: _previewImages,
      onVideoFullscreen: _openVideoFullscreen,
      onSaveImage: _saveDataUriImage,
      onRequestLinkCandidates: _linkCandidates,
      onRequestLinkPreview: _linkPreview,
      onOpenDiaryLink: widget.onOpenDiaryLink,
      metaJson: widget.metaJson,
      metaReady: widget.metaReady,
      linksJson: widget.linksJson,
      onPickDate: widget.onPickDate,
      onPickTime: widget.onPickTime,
      onPickCategory: widget.onPickCategory,
      onAddTag: widget.onAddTag,
      onRemoveTag: widget.onRemoveTag,
      onChangeMood: widget.onChangeMood,
      onChangeWeather: widget.onChangeWeather,
      onClearWeather: widget.onClearWeather,
      onFetchWeather: widget.onFetchWeather,
      onFetchPosition: widget.onFetchPosition,
      onLocateForPlaces: widget.onLocateForPlaces,
      onPickPlace: widget.onPickPlace,
      onNewPlace: widget.onNewPlace,
      onManagePlaces: widget.onManagePlaces,
      onClearPosition: widget.onClearPosition,
      onOpenGraph: widget.onOpenGraph,
      firstLineIndent: widget.firstLineIndent,
      fontScale: widget.fontScale,
      fontResolver: () => editorFont,
      mediaResolver: appMediaResolver,
      compactHeader: widget.compactHeader,
    );
  }
}
