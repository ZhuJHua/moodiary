import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_lock/moodiary_lock.dart';
import 'package:moodiary_migration/moodiary_migration.dart'
    show desktopMigrationRoutes;
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../shell/desktop_scope.dart';
import '../shell/desktop_shell.dart';
import '../shell/media_link.dart';

export 'package:moodiary_router/moodiary_router.dart';

part 'router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) => createAppRouter(ref, [
  moodiaryRoute(
    path: DiaryHomeRoute.path,
    builder: (_, _) => const DesktopShell(),
  ),
  ...desktopMediaRoutes(),
  moodiaryRoute(
    path: LockRoute.path,
    builder: (_, state) => DesktopLockPage.fromRoute(state),
  ),
  for (final path in [
    DiaryRoute.path,
    ShareRoute.path,
    NewDiaryRoute.path,
    RecycleRoute.path,
    DiarySearchRoute.path,
    DiaryManagerRoute.path,
    CategoryManagerRoute.path,
    TagManagerRoute.path,
    PlaceManagerRoute.path,
    MapRoute.path,
    MoodInsightsRoute.path,
    CalendarRoute.path,
    DiaryGraphRoute.path,
    AssistantConversationRoute.path,
    SettingRoute.path,
    GeneralRoute.path,
    AppearanceRoute.path,
    PrivacyRoute.path,
    LicensesRoute.path,
    ReminderRoute.path,
    EditorToolbarSettingRoute.path,
    BackupSyncRoute.path,
    ExportRoute.path,
    ExportFormatRoute.path,
    ImportMarkdownRoute.path,
    SyncLogRoute.path,
    LanSendRoute.path,
    LanReceiveRoute.path,
    AssistantSettingRoute.path,
    AssistantMemoriesRoute.path,
    AssistantNotesRoute.path,
    AssistantToolsRoute.path,
    LocalModelsRoute.path,
    AssistantProvidersRoute.path,
    AssistantProviderPickerRoute.path,
    AssistantProviderEditRoute.path,
    McpRoute.path,
    FontRoute.path,
    AccentRoute.path,
    ServicesRoute.path,
    StorageRoute.path,
    AboutRoute.path,
    DiarySettingRoute.path,
  ])
    moodiaryRoute(path: path, builder: (_, state) => _WorkspaceLink(state)),
  ...desktopMigrationRoutes(resumeStartup: () => resumeDataStartup(ref)),
]);

class _WorkspaceLink extends ConsumerStatefulWidget {
  const _WorkspaceLink(this.route);
  final GoRouterState route;
  @override
  ConsumerState<_WorkspaceLink> createState() => _WorkspaceLinkState();
}

class _WorkspaceLinkState extends ConsumerState<_WorkspaceLink> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final nav = DesktopScope.of(context);
      final openSettings = DesktopScope.hostOf(context).onOpenSettings;
      final params = widget.route.params;
      final path = widget.route.matchedLocation;
      if ((path, params['diary_id']) case (ShareRoute.path, final String id)) {
        await ref.read(diaryShareHandlerProvider)(context, id);
        if (!mounted) return;
      }
      const DiaryHomeRoute().go(context);
      switch (path) {
        case ShareRoute.path:
          if (params['diary_id'] == null) openSettings(ExportRoute.path);
        case DiaryRoute.path:
          ref.read(homeDiaryFilterProvider.notifier).reset();
          if (params['diary_id'] case final String id) nav.open(id);
        case NewDiaryRoute.path:
          if (params['category_id'] case final String category) {
            ref
                .read(homeDiaryFilterProvider.notifier)
                .select(DiaryFilter.category(category));
          }
          nav.create();
        case DiarySearchRoute.path:
          nav.showResults();
        case DiaryGraphRoute.path:
          nav.showGraph(params['diary_id'] as String?);
        case CalendarRoute.path:
          nav.select(.calendar);
        case RecycleRoute.path:
          nav.select(.recycle);
        case MoodInsightsRoute.path:
          nav.select(.insights);
        case MapRoute.path || PlaceManagerRoute.path:
          nav.select(.places);
        case DiaryManagerRoute.path || CategoryManagerRoute.path:
          nav.select(.categories);
        case TagManagerRoute.path:
          nav.select(.tags);
        case AssistantConversationRoute.path:
          if (params['cited_diary_id'] case final String id) {
            nav.askAssistant(id);
          } else if (params['session_id'] case final String id) {
            nav.openSession(id);
          } else {
            nav.select(.assistant);
          }
        case SettingRoute.path:
          openSettings(null);
        default:
          if (path == ExportFormatRoute.path && params['format'] == null) {
            openSettings(ExportRoute.path);
          } else {
            openSettings(path, params: params);
          }
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Center(child: MSpinner());
}
