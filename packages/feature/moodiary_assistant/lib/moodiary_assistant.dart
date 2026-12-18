library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/assistant_notes_page.dart';
import 'src/presentation/assistant_page.dart';
import 'src/presentation/assistant_provider_edit_page.dart';
import 'src/presentation/assistant_provider_list_page.dart';
import 'src/presentation/assistant_provider_picker_page.dart';
import 'src/presentation/assistant_setting_page.dart';
import 'src/presentation/memory_list_page.dart';
import 'src/presentation/services_page.dart';

export 'src/assistant_providers.dart';
export 'src/data/assistant.dart';
export 'src/data/impl/rig_assistant.dart';
export 'src/presentation/assistant_page.dart';
export 'src/presentation/assistant_summary_tile.dart';
export 'src/presentation/services_page.dart';

List<RouteBase> assistantRoutes() => [
  moodiaryRoute(
    path: AssistantSettingRoute.path,
    builder: (_, _) => const AssistantSettingPage(),
  ),
  moodiaryRoute(
    path: AssistantMemoriesRoute.path,
    builder: (_, _) => const MemoryListPage(),
  ),
  moodiaryRoute(
    path: AssistantNotesRoute.path,
    builder: (_, _) => const AssistantNotesPage(),
  ),
  moodiaryRoute(
    path: AssistantProvidersRoute.path,
    builder: (_, _) => const AssistantProviderListPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderPickerRoute.path,
    builder: (_, _) => const AssistantProviderPickerPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderEditRoute.path,
    builder: (_, state) => AssistantProviderEditPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: AssistantConversationRoute.path,
    builder: (_, state) => AssistantPage.fromRoute(state),
  ),
];

List<RouteBase> desktopAssistantRoutes() => [
  moodiaryRoute(
    path: AssistantSettingRoute.path,
    builder: (_, _) => const DesktopAssistantSettingPage(),
  ),
  moodiaryRoute(
    path: AssistantMemoriesRoute.path,
    builder: (_, _) => const DesktopMemoryListPage(),
  ),
  moodiaryRoute(
    path: AssistantNotesRoute.path,
    builder: (_, _) => const DesktopAssistantNotesPage(),
  ),
  moodiaryRoute(
    path: AssistantProvidersRoute.path,
    builder: (_, _) => const DesktopAssistantProviderListPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderPickerRoute.path,
    builder: (_, _) => const DesktopAssistantProviderPickerPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderEditRoute.path,
    builder: (_, state) => DesktopAssistantProviderEditPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: AssistantToolsRoute.path,
    builder: (_, _) => const DesktopAssistantToolsPage(),
  ),
  moodiaryRoute(
    path: ServicesRoute.path,
    builder: (_, _) => const DesktopServicesPage(),
  ),
];
