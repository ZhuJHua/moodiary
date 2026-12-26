import 'package:path/path.dart' as p;

abstract final class FileExtensions {
  static const images = [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'webp',
    'heic',
    'heif',
  ];
  static const videos = ['mp4', 'm4v', 'mov'];

  static const audio = [
    'mp3',
    'wav',
    'aac',
    'm4a',
    'flac',
    'aiff',
    'aif',
    'opus',
    'ogg',
    'oga',
    'caf',
    'amr',
  ];
  static const markdown = ['md', 'markdown'];
  static const textDocuments = [
    'md',
    'markdown',
    'txt',
    'csv',
    'tsv',
    'json',
    'jsonl',
    'yaml',
    'yml',
    'toml',
    'xml',
    'html',
    'htm',
    'css',
    'log',
    'ini',
    'conf',
    'cfg',
    'sql',
    'sh',
    'dart',
    'rs',
    'py',
    'js',
    'ts',
    'tsx',
    'jsx',
    'swift',
    'kt',
    'java',
    'c',
    'cc',
    'cpp',
    'h',
    'hpp',
    'go',
    'tex',
    'rst',
    'org',
  ];
  static const zip = ['zip'];

  static bool _matches(String path, List<String> extensions) {
    final ext = p.extension(path);
    return ext.isNotEmpty &&
        extensions.contains(ext.substring(1).toLowerCase());
  }

  static bool isImage(String path) => _matches(path, images);
  static bool isVideo(String path) => _matches(path, videos);
  static bool isAudio(String path) => _matches(path, audio);
  static bool isMarkdown(String path) => _matches(path, markdown);
  static bool isTextDocument(String path) => _matches(path, textDocuments);
  static bool isZip(String path) => _matches(path, zip);
}
