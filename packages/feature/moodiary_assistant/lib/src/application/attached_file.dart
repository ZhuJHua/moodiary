import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_files/moodiary_files.dart';

import 'html_attachment_text.dart';

typedef AttachedTextFile = ({String name, String content});

typedef UnpackedUserTurn = ({
  String? diaryId,
  List<AttachedTextFile> files,
  String text,
});

const int kMaxAttachedTextFileBytes = 512 * 1024;
const int kMaxPendingAttachedFiles = 5;

const String _filePrefix = '[file:';

String _basename(String path) {
  final sep = math.max(path.lastIndexOf('/'), path.lastIndexOf(r'\'));
  return sep < 0 ? path : path.substring(sep + 1);
}

String attachedFileExtension(String name) {
  final base = _basename(name);
  final dot = base.lastIndexOf('.');
  return dot > 0 && dot < base.length - 1
      ? base.substring(dot + 1).toLowerCase()
      : '';
}

bool _isHtmlExtension(String ext) => ext == 'html' || ext == 'htm';

String encodeAttachedFiles(List<AttachedTextFile> files, String text) {
  if (files.isEmpty) return text;
  final buffer = StringBuffer();
  for (final file in files) {
    buffer
      ..write(_filePrefix)
      ..write(jsonEncode(file.name))
      ..write(':')
      ..write(file.content.length)
      ..write(']\n')
      ..write(file.content)
      ..write('\n');
  }
  buffer.write(text);
  return buffer.toString();
}

({List<AttachedTextFile> files, String text}) splitAttachedFiles(String text) {
  if (!text.startsWith('$_filePrefix"')) {
    return (files: const [], text: text);
  }
  final files = <AttachedTextFile>[];
  var offset = 0;
  while (text.startsWith('$_filePrefix"', offset)) {
    final lineEnd = text.indexOf('\n', offset);
    if (lineEnd < 0 || text.codeUnitAt(lineEnd - 1) != 0x5D /* ']' */ ) break;
    final inner = text.substring(offset + _filePrefix.length, lineEnd - 1);
    final colon = inner.lastIndexOf(':');
    if (colon <= 1) break;
    final length = int.tryParse(inner.substring(colon + 1));
    if (length == null || length < 0) break;
    final bodyStart = lineEnd + 1;
    final bodyEnd = bodyStart + length;
    if (text.length <= bodyEnd || text.codeUnitAt(bodyEnd) != 0x0A) break;
    final String name;
    try {
      final decoded = jsonDecode(inner.substring(0, colon));
      if (decoded is! String || decoded.isEmpty) break;
      name = decoded;
    } on FormatException {
      break;
    }
    files.add((name: name, content: text.substring(bodyStart, bodyEnd)));
    offset = bodyEnd + 1;
  }
  if (files.isEmpty) return (files: const [], text: text);
  return (files: List.unmodifiable(files), text: text.substring(offset));
}

UnpackedUserTurn unpackUserTurn(String raw) {
  final (:diaryId, text: afterCite) = splitDiaryCitation(raw);
  final (:files, :text) = splitAttachedFiles(afterCite);
  return (diaryId: diaryId, files: files, text: text);
}

String formatUserTurnForModel({
  required String text,
  List<AttachedTextFile> files = const [],
  String? citedDiaryId,
  bool expandContinue = true,
}) {
  final prompt = expandContinue && text == continueTurnMarker
      ? continueTurnForModel
      : text;
  final withFiles = attachedFilesForModel(files, prompt);
  return citedDiaryId != null && citedDiaryId.isNotEmpty
      ? diaryCitationForModel(citedDiaryId, withFiles)
      : withFiles;
}

String attachedFilesForModel(List<AttachedTextFile> files, String text) {
  if (files.isEmpty) return text;
  return [
    for (final file in files) _formatFileForModel(file),
    if (text.isNotEmpty) text,
  ].join('\n\n');
}

String _formatFileForModel(AttachedTextFile file) {
  var fence = '````';
  while (file.content.contains(fence)) {
    fence = '$fence`';
  }
  final ext = attachedFileExtension(file.name);
  final lang = _isHtmlExtension(ext) ? 'md' : ext;
  return 'Attached file "${file.name}":\n$fence$lang\n${file.content}\n$fence';
}

enum TextFileReadFailure { tooLarge, unsupportedText }

typedef ReadAttachedTextResult = ({
  List<AttachedTextFile> files,
  TextFileReadFailure? failure,
});

Future<ReadAttachedTextResult> readAttachedTextFiles(
  Iterable<XFile> picked, {
  int maxBytes = kMaxAttachedTextFileBytes,
}) async {
  final files = <AttachedTextFile>[];
  TextFileReadFailure? failure;
  for (final xfile in picked) {
    try {
      if (await xfile.length() > maxBytes) {
        failure ??= .tooLarge;
        continue;
      }
      final bytes = await xfile.readAsBytes();
      if (bytes.contains(0)) {
        failure ??= .unsupportedText;
        continue;
      }
      var content = utf8.decode(bytes);
      if (content.startsWith('\uFEFF')) content = content.substring(1);
      final name = _basename(xfile.name.isNotEmpty ? xfile.name : xfile.path);
      if (name.isEmpty) {
        failure ??= .unsupportedText;
        continue;
      }
      if (_isHtmlExtension(attachedFileExtension(name))) {
        content = extractHtmlAttachmentText(content);
      }
      files.add((name: name, content: content));
    } on FormatException {
      failure ??= .unsupportedText;
    } on IOException {
      failure ??= .unsupportedText;
    }
  }
  return (files: files, failure: failure);
}
