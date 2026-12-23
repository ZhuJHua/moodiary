import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:mime/mime.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:path/path.dart' as p;

enum ImportMediaKind { image, video, audio, file }

abstract interface class ImportMediaStore {
  Future<String?> save(String path, ImportMediaKind kind);
}

class AppImportMediaStore implements ImportMediaStore {
  const AppImportMediaStore(this.decoder);

  final IHeifDecoder decoder;

  @override
  Future<String?> save(String path, ImportMediaKind kind) async {
    if (await _reuseLocal(path, kind) case final name?) return name;
    switch (kind) {
      case .image:
        return MediaManager.saveImage(
          XFile(path),
          decoder: decoder,
          reuseExisting: false,
        );
      case .video:
        final saved = await MediaManager.saveVideo(
          videoFileList: [XFile(path)],
          reuseExisting: false,
        );
        return saved[path];
      case .audio:
        return _saveAudio(path);
      case .file:
        return (await MediaManager.saveAttachment(XFile(path)))?.name;
    }
  }

  Future<String?> _reuseLocal(String path, ImportMediaKind kind) async {
    final name = p.basename(path);
    if (!name.startsWith('${kind.name}-')) return null;
    final local = File(AppFiles.getRealPath(kind.name, name));
    if (!local.existsSync()) return null;
    if (!await sameFileContent(File(path), local)) return null;
    switch (kind) {
      case .image || .file:
        return name;
      case .video:
        return File(AppFiles.getRealPath('thumbnail', name)).existsSync()
            ? name
            : null;
      case .audio:
        return name;
    }
  }

  static Future<bool> sameFileContent(File a, File b) async {
    if (await a.length() != await b.length()) return false;
    return await sampleDigest(a) == await sampleDigest(b);
  }

  static Future<Digest> sampleDigest(File file) async {
    final length = await file.length();
    final raf = await file.open();
    try {
      final bytes = BytesBuilder(copy: false)..add(_lengthBytes(length));
      for (final start in _sampleOffsets(length)) {
        await raf.setPosition(start);
        bytes.add(await raf.read(sampleBytes));
      }
      return md5.convert(bytes.takeBytes());
    } finally {
      await raf.close();
    }
  }

  static const int sampleBytes = 64 * 1024;

  static List<int> _sampleOffsets(int length) {
    if (length <= sampleBytes) return const [0];
    final middle = (length - sampleBytes) ~/ 2;
    final tail = length - sampleBytes;
    return {0, middle, tail}.toList();
  }

  static List<int> _lengthBytes(int length) => [
    for (var i = 0; i < 8; i++) (length >> (8 * i)) & 0xff,
  ];

  Future<String?> _saveAudio(String path) async {
    final ext = p.extension(path).toLowerCase();
    final name = 'audio-${uuidV7()}$ext';
    final target = AppFiles.getRealPath('audio', name);
    try {
      await File(path).copy(target);
      final duration = await probeAudioDuration(target);
      if (duration == null) {
        await AppFiles.deleteFile(target);
        return null;
      }
      return name;
    } catch (e, st) {
      logger.e('导入音频失败：$path', error: e, stackTrace: st);
      await AppFiles.deleteFile(target);
      return null;
    }
  }
}

// Before the tiptap conversion, which routes media nodes by prefix.
class ImportMediaStage {
  final Directory _root;
  final ImportMediaStore _store;
  final Map<String, String?> _saved = {};

  int missing = 0;

  final Map<String, AttachmentInfo> _attachments = {};

  ImportMediaStage(this._root, this._store);

  AttachmentInfo? attachmentInfo(String name) => _attachments[name];

  static final RegExp _link = RegExp(
    r'(!?)\[((?:[^\]\\]|\\.)*)\]\(\s*(<[^>]*>|[^\s)]+)(?:\s+"([^"]*)")?\s*\)',
  );
  static final RegExp _scheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*:');

  static const _imageExts = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
    '.heic',
    '.heif',
  };
  static const _videoExts = {'.mp4', '.mov', '.m4v', '.webm', '.mkv', '.3gp'};
  static const _audioExts = {
    '.m4a',
    '.mp3',
    '.aac',
    '.wav',
    '.ogg',
    '.oga',
    '.opus',
    '.flac',
    '.amr',
  };

  static ImportMediaKind? kindOf(String path) {
    final ext = p.extension(path).toLowerCase();
    if (_imageExts.contains(ext)) return .image;
    if (_videoExts.contains(ext)) return .video;
    if (_audioExts.contains(ext)) return .audio;
    return null;
  }

  static bool _isAttachmentPath(String path) =>
      p.basename(p.dirname(path)) == 'file' ||
      p.basename(path).startsWith('file-');

  Future<String> rewrite(
    String markdown,
    String markdownPath, {
    void Function(ImportMediaKind, String)? onSaved,
  }) async {
    final dir = p.dirname(markdownPath);
    final out = StringBuffer();
    var last = 0;
    for (final m in _link.allMatches(markdown)) {
      out.write(markdown.substring(last, m.start));
      last = m.end;
      final replaced = await _replace(m, dir, onSaved);
      out.write(replaced ?? m.group(0));
    }
    out.write(markdown.substring(last));
    return out.toString();
  }

  Future<String?> _replace(
    RegExpMatch m,
    String dir,
    void Function(ImportMediaKind, String)? onSaved,
  ) async {
    final raw = m.group(3)!;
    var target = raw;
    if (target.startsWith('<')) target = target.substring(1, target.length - 1);
    if (target.isEmpty || target.startsWith('#') || _scheme.hasMatch(target)) {
      return null;
    }
    final degraded = m.group(1) == '!' ? '[${m.group(2)}]($raw)' : null;
    try {
      target = Uri.decodeComponent(target);
    } catch (_) {}
    if (p.isAbsolute(target)) return degraded;

    final resolved = p.normalize(p.join(dir, target));
    if (!p.isWithin(_root.path, resolved) && resolved != _root.path) {
      return degraded;
    }
    final ImportMediaKind? kind =
        degraded == null && _isAttachmentPath(resolved)
        ? .file
        : kindOf(resolved);
    if (kind == null) return degraded;
    if (!File(resolved).existsSync()) {
      missing++;
      return degraded;
    }
    final name = await _save(resolved, kind);
    if (name == null) {
      missing++;
      return degraded;
    }
    onSaved?.call(kind, name);
    if (kind == .file) {
      _attachments[name] = (
        mime: lookupMimeType(resolved),
        size: File(resolved).lengthSync(),
      );
      final text = m.group(2)!.trim().isEmpty
          ? p
                .basename(resolved)
                .replaceAllMapped(_punctuation, (c) => '\\${c[0]}')
          : m.group(2);
      return '[$text]($name)';
    }
    var label = m.group(2)!;
    if (m.group(1) != '!' && kind != .image) {
      final withoutPrefix = label.replaceFirst(_exportMediaPrefix, '');
      if (withoutPrefix != label) {
        label = withoutPrefix == p.basename(resolved) ? '' : withoutPrefix;
      }
    }
    final title = m.group(4);
    final alt = label.trim().isNotEmpty
        ? label
        : title != null && title.trim().isNotEmpty
        ? title.replaceAllMapped(_punctuation, (c) => '\\${c[0]}')
        : kind == .image
        ? ''
        : p
              .basenameWithoutExtension(resolved)
              .replaceAllMapped(_punctuation, (c) => '\\${c[0]}');
    return '![$alt]($name)';
  }

  static final RegExp _punctuation = RegExp(r'[!-/:-@\[-`{-~]');
  static final RegExp _exportMediaPrefix = RegExp(
    r'^(?:Video|Audio|视频|音频)[：:]\s*',
  );

  Future<String?> _save(String path, ImportMediaKind kind) async {
    if (_saved.containsKey(path)) return _saved[path];
    final name = await _store.save(path, kind);
    _saved[path] = name;
    return name;
  }
}
