class MediaItem {
  final String fileName;

  final String? name;
  final String? mime;

  final String diaryId;

  final DateTime time;

  const MediaItem({
    required this.fileName,
    this.name,
    this.mime,
    required this.diaryId,
    required this.time,
  });

  // Must match the ORDER BY in DiaryRepository.getMediaItems.
  static int compare(MediaItem a, MediaItem b) {
    final c = b.time.compareTo(a.time);
    return c != 0 ? c : b.diaryId.compareTo(a.diaryId);
  }
}
