import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_export/moodiary_export.dart';
import 'package:mui/mui.dart';

import '../window/desktop_window.dart';
import 'navigation.dart';

class DesktopScope extends InheritedNotifier<DesktopNavigation> {
  DesktopScope({super.key, required this.host, required Widget child})
    : super(
        notifier: host.navigation,
        child: DesktopDiaryHostScope(
          host: host,
          notifier: host.navigation,
          child: child,
        ),
      );

  final DesktopDiaryHost host;

  static DesktopNavigation of(BuildContext context) => maybeOf(context)!;

  static DesktopNavigation? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopScope>()?.notifier;

  static DesktopDiaryHost hostOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DesktopScope>()!.host;
}

final class DesktopDiaryHost implements DesktopDiaryWorkspaceHost {
  DesktopDiaryHost(this.navigation, {required this.onOpenSettings});

  final DesktopNavigation navigation;
  final void Function(String? path, {Map<String, dynamic>? params})
  onOpenSettings;

  @override
  final editor = DiaryCommandRegistry<DiaryEditorCommands>();
  @override
  final entries = DiaryCommandRegistry<DiaryListCommands>();
  @override
  final calendar = DiaryCommandRegistry<DiaryCalendarCommands>();

  Future<void> guardPlaceChange(
    List<String> removed,
    Future<void> Function(PlaceDraft?) commit,
  ) => entries.current?.guardPlaceChange(removed, commit) ?? commit(null);

  @override
  bool get listHidden => navigation.listHidden;
  @override
  bool get canToggleDiaryList => navigation.canToggleDiaryList;
  @override
  bool get results => navigation.results;
  @override
  bool get calendarYear => navigation.calendarYear;
  @override
  DesktopDrawer? get drawer => navigation.drawer;

  @override
  void setDiariesEmpty(bool value) => navigation.setDiariesEmpty(value);
  @override
  void setHasSelectedDiary(bool value) => navigation.setHasSelectedDiary(value);
  @override
  void showGraph([String? id]) => navigation.showGraph(id);
  @override
  void settings(String path) => onOpenSettings(path);
  @override
  void open(String id) => navigation.open(id);
  @override
  void create(DateTime day) => navigation.create(day);
  @override
  void setCalendarYear(bool value) => navigation.setCalendarYear(value);
  @override
  void toggleList() => navigation.toggleList();
  @override
  void setCanToggleDiaryList(bool value) =>
      navigation.setCanToggleDiaryList(value);
  @override
  void showDrawer(DesktopDrawer? next) => navigation.showDrawer(next);
  @override
  void askAssistant(String id) => navigation.askAssistant(id);
  @override
  void showResults() => navigation.showResults();
  @override
  void closeResults() => navigation.select(navigation.section);

  @override
  bool canDeliver() => desktopWindow.canDeliver();
  @override
  Future<void> exportDiaries(
    BuildContext context,
    WidgetRef ref,
    Set<String> ids,
  ) => exportDesktopDiaries(
    context,
    ids,
    registry: ref.read(openDiaryRegistryProvider),
    canDeliver: canDeliver,
  );
  @override
  Future<void> restore(BuildContext context, WidgetRef ref) =>
      restoreBackup(context, ref, desktop: true);
}
