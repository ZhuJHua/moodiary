import 'package:flutter/services.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

const sidebarBreakpoint = 1140.0;
bool isDesktopSidebarRail(double windowWidth, {required bool collapsed}) =>
    collapsed || windowWidth < sidebarBreakpoint;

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

  String label(BuildContext context) => switch (this) {
    diaries => context.l10n.diary.diaries,
    calendar => context.l10n.app.meCalendar,
    insights => context.l10n.app.meSectionRecall,
    media => context.l10n.common.media,
    assistant => context.l10n.app.homeNavigatorAssistant,
    categories => context.l10n.common.category,
    tags => context.l10n.diary.tags,
    places => context.l10n.diary.mapPlaces,
    recycle => context.l10n.app.recycle,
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

class DesktopNavigation extends ChangeNotifier {
  DesktopNavigation({this.clearSearch});

  final VoidCallback? clearSearch;
  DesktopSection section = .diaries;
  bool collapsed = false;
  DesktopDrawer? drawer;
  bool listHidden = false;
  bool canToggleDiaryList = false;
  bool assistantListHidden = false;

  void showDrawer(DesktopDrawer? next) {
    if (drawer == next) return;
    drawer = next;
    notifyListeners();
  }

  void toggleList() {
    listHidden = !listHidden;
    notifyListeners();
  }

  void setCanToggleDiaryList(bool value) {
    if (canToggleDiaryList == value) return;
    canToggleDiaryList = value;
    notifyListeners();
  }

  void toggleAssistantList() {
    assistantListHidden = !assistantListHidden;
    notifyListeners();
  }

  bool results = false;
  String? openId;
  DateTime? draftDay;
  int openRequest = 0;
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

  bool hasSelectedDiary = false;

  bool graphVisible = false;
  String? graphCenter;
  bool graphDetails = true;
  bool insightDetails = true;
  bool calendarDetails = true;
  bool calendarYear = false;
  ({DateTime date, int sequence})? calendarRequest;

  void showGraph([String? id]) {
    section = .diaries;
    results = false;
    clearSearch?.call();
    drawer = null;
    graphCenter = id;
    graphVisible = true;
    notifyListeners();
  }

  void toggleGraphDetails() {
    graphDetails = !graphDetails;
    notifyListeners();
  }

  void toggleInsightDetails() {
    insightDetails = !insightDetails;
    notifyListeners();
  }

  void toggleCalendarDetails() {
    calendarDetails = !calendarDetails;
    notifyListeners();
  }

  void setCalendarYear(bool value) {
    if (calendarYear == value) return;
    calendarYear = value;
    notifyListeners();
  }

  void showCalendar(DateTime date) {
    calendarRequest = (
      date: date,
      sequence: (calendarRequest?.sequence ?? 0) + 1,
    );
    select(.calendar);
  }

  void select(DesktopSection value) {
    if (section == value && !results && !graphVisible && drawer == null) return;
    drawer = null;
    graphVisible = false;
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
    graphVisible = false;
    drawer = null;
    results = true;
    notifyListeners();
  }

  void open(String id) {
    graphVisible = false;
    drawer = null;
    openId = id;
    openRequest++;
    results = false;
    clearSearch?.call();
    section = .diaries;
    notifyListeners();
  }

  void create([DateTime? day]) {
    graphVisible = false;
    drawer = null;
    draftDay = day;
    openId = null;
    newDiary++;
    results = false;
    clearSearch?.call();
    section = .diaries;
    diariesEmpty = false;
    notifyListeners();
  }

  ({String id, int sequence})? assistantCitation;
  ({String id, int sequence})? assistantSession;
  void openSession(String id) {
    assistantCitation = null;
    assistantSession = (
      id: id,
      sequence: (assistantSession?.sequence ?? 0) + 1,
    );
    if (section == .assistant && !results) {
      notifyListeners();
    } else {
      select(.assistant);
    }
  }

  int settingsRevision = 0;

  void askAssistant(String id) {
    assistantSession = null;
    assistantCitation = (
      id: id,
      sequence: (assistantCitation?.sequence ?? 0) + 1,
    );
    select(.assistant);
  }

  void settingsClosed() {
    settingsRevision++;
    notifyListeners();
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
    if (!value) {
      listHidden = false;
      canToggleDiaryList = false;
      if (drawer == .details) drawer = null;
    }
    hasSelectedDiary = value;
    notifyListeners();
  }
}
