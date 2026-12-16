import 'package:flutter/services.dart';
import 'package:moodiary_diary/moodiary_diary.dart' show PlaceChangeGuard;
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

bool isDesktopSidebarRail(double windowWidth, {required bool collapsed}) =>
    collapsed ||
    !MListDetail.fitsWidth(windowWidth - MSidebar.width, minDetailWidth: 620);

enum DesktopSection {
  diaries(LucideIcons.bookOpen),
  calendar(LucideIcons.calendarDays),
  insights(LucideIcons.chartNoAxesCombined),
  media(LucideIcons.images),
  assistant(LucideIcons.bot),
  categories(LucideIcons.folder),
  tags(LucideIcons.tags),
  places(LucideIcons.mapPin),
  recycle(LucideIcons.trash2);

  const DesktopSection(this.icon);
  final IconData icon;

  String label(Translations t) => switch (this) {
    diaries => t.desktop.diaries,
    calendar => t.app.meCalendar,
    insights => t.app.meSectionRecall,
    media => t.common.media,
    assistant => t.app.homeNavigatorAssistant,
    categories => t.common.category,
    tags => t.diary.tags,
    places => t.diary.mapPlaces,
    recycle => t.app.recycle,
  };

  static const keys = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];
}

enum DiaryCommand {
  find,
  replace,
  image,
  record,
  link,
  tags,
  metadata,
  copy,
  export,
  search,
}

class DesktopNavigation extends ChangeNotifier {
  DesktopNavigation({this.onOpenSettings, this.onImportMarkdown});
  final ValueChanged<String>? onImportMarkdown;

  final ValueChanged<String?>? onOpenSettings;

  DesktopSection section = .diaries;
  bool collapsed = false;
  bool results = false;
  String? openId;
  DateTime? draftDay;
  int openRequest = 0;
  VoidCallback? clearSearch;
  int newDiary = 0;
  bool diariesEmpty = false;
  ({MediaType type, String? diaryId, String? fileName, int sequence})?
  mediaRequest;

  void showMedia(MediaType type, String? diaryId, String? fileName) {
    mediaRequest = (
      type: type,
      diaryId: diaryId,
      fileName: fileName,
      sequence: (mediaRequest?.sequence ?? 0) + 1,
    );
    if (section == .media && !results) {
      notifyListeners();
    } else {
      select(.media);
    }
  }

  bool mediaDetailsAvailable = false;

  void setMediaDetailsAvailable(bool available) {
    if (mediaDetailsAvailable == available) return;
    mediaDetailsAvailable = available;
    notifyListeners();
  }

  bool hasSelectedDiary = false;

  ValueChanged<DiaryCommand>? editorCommand;
  bool Function()? hasTextSelection;
  VoidCallback? recycleCurrent;
  ValueChanged<String>? recycleEntry;
  PlaceChangeGuard? guardPlaceChange;
  VoidCallback? selectAllEntries;
  VoidCallback? calendarToday;

  void select(DesktopSection value) {
    if (section == value && !results) return;
    results = false;
    clearSearch?.call();
    section = value;
    notifyListeners();
  }

  final _findRequests = <DesktopSection, int>{};

  int findRequest(DesktopSection section) => _findRequests[section] ?? 0;

  void findInSection() {
    _findRequests[section] = findRequest(section) + 1;
    notifyListeners();
  }

  void showResults() {
    results = true;
    notifyListeners();
  }

  void open(String id) {
    openId = id;
    openRequest++;
    results = false;
    clearSearch?.call();
    section = .diaries;
    notifyListeners();
  }

  void create([DateTime? day]) {
    draftDay = day;
    openId = null;
    newDiary++;
    results = false;
    clearSearch?.call();
    section = .diaries;
    diariesEmpty = false;
    notifyListeners();
  }

  void settings([String? path]) {
    onOpenSettings?.call(path);
  }

  void toggleSidebar() {
    collapsed = !collapsed;
    notifyListeners();
  }

  void setDiariesEmpty(bool value) {
    if (diariesEmpty == value) return;
    diariesEmpty = value;
    notifyListeners();
  }

  void setHasSelectedDiary(bool value) {
    if (hasSelectedDiary == value) return;
    hasSelectedDiary = value;
    notifyListeners();
  }
}

class DesktopScope extends InheritedNotifier<DesktopNavigation> {
  const DesktopScope({
    super.key,
    required DesktopNavigation navigation,
    required super.child,
  }) : super(notifier: navigation);

  static DesktopNavigation of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopScope>()!.notifier!;

  static DesktopNavigation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopScope>()?.notifier;
}
