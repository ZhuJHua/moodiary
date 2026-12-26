import 'dart:math' as math;

typedef AttachedTextFile = ({String name, String content});

String attachedFileExtension(String name) {
  final base = name.substring(
    math.max(name.lastIndexOf('/'), name.lastIndexOf(r'\')) + 1,
  );
  final dot = base.lastIndexOf('.');
  return dot > 0 && dot < base.length - 1
      ? base.substring(dot + 1).toLowerCase()
      : '';
}

/// HTML attachments are read as Markdown.
bool isHtmlAttachment(String name) =>
    const {'html', 'htm'}.contains(attachedFileExtension(name));

String attachedFileForModel(AttachedTextFile file) {
  var fence = '````';
  while (file.content.contains(fence)) {
    fence = '$fence`';
  }
  final lang = isHtmlAttachment(file.name)
      ? 'md'
      : attachedFileExtension(file.name);
  return 'Attached file "${file.name}":\n$fence$lang\n${file.content}\n$fence';
}

String attachedFilesForModel(List<AttachedTextFile> files, String text) => [
  for (final file in files) attachedFileForModel(file),
  if (text.isNotEmpty || files.isEmpty) text,
].join('\n\n');
