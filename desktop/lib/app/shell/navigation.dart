import 'package:flutter/services.dart';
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
  ];
}

class DesktopNavigation extends ChangeNotifier {
  DesktopNavigation({this.onOpenSettings});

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
  bool hasSelectedDiary = false;

  void select(DesktopSection value) {
    if (section == value && !results) return;
    results = false;
    clearSearch?.call();
    section = value;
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
