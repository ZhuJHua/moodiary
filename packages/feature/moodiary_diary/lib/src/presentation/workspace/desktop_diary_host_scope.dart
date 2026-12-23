import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:mui/mui.dart';

const detailsBreakpoint = 1100.0;

enum DesktopDrawer { sidebar, details }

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

typedef DiaryEditorCommands = ({
  ValueChanged<DiaryCommand> execute,
  bool Function() hasTextSelection,
});

typedef DiaryListCommands = ({
  VoidCallback recycleCurrent,
  ValueChanged<String> recycleEntry,
  bool Function() selectAll,
  PlaceChangeGuard guardPlaceChange,
});

typedef DiaryCalendarCommands = ({VoidCallback today});

final class DiaryCommandRegistry<T extends Object> {
  final _registrations = <Object, T>{};

  T? get current => _registrations.values.lastOrNull;

  VoidCallback register(T commands) {
    final token = Object();
    _registrations[token] = commands;
    return () => _registrations.remove(token);
  }
}

abstract interface class DesktopDiaryWorkspaceHost {
  bool get listHidden;
  bool get canToggleDiaryList;
  bool get results;
  bool get calendarYear;
  DesktopDrawer? get drawer;
  DiaryCommandRegistry<DiaryEditorCommands> get editor;
  DiaryCommandRegistry<DiaryListCommands> get entries;
  DiaryCommandRegistry<DiaryCalendarCommands> get calendar;

  void setDiariesEmpty(bool value);
  void setHasSelectedDiary(bool value);
  void showGraph([String? id]);
  void settings(String path);
  void open(String id);
  void create(DateTime day);
  void setCalendarYear(bool value);
  void toggleList();
  void setCanToggleDiaryList(bool value);
  void showDrawer(DesktopDrawer? next);
  void askAssistant(String id);
  void showResults();
  void closeResults();
  bool canDeliver();
  Future<void> exportDiaries(
    BuildContext context,
    WidgetRef ref,
    Set<String> ids,
  );
  Future<void> restore(BuildContext context, WidgetRef ref);
}

class DesktopDiaryHostScope extends InheritedNotifier<Listenable> {
  const DesktopDiaryHostScope({
    super.key,
    required this.host,
    required super.notifier,
    required super.child,
  });

  final DesktopDiaryWorkspaceHost host;

  @override
  bool updateShouldNotify(DesktopDiaryHostScope oldWidget) =>
      host != oldWidget.host || super.updateShouldNotify(oldWidget);

  static DesktopDiaryWorkspaceHost of(BuildContext context) =>
      maybeOf(context)!;
  static DesktopDiaryWorkspaceHost? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DesktopDiaryHostScope>()?.host;
  static DesktopDiaryWorkspaceHost? watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopDiaryHostScope>()?.host;
}
