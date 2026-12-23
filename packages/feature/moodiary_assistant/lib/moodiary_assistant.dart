library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/chat/mobile_assistant_page.dart';
import 'src/presentation/provider/desktop_assistant_provider_edit_page.dart';
import 'src/presentation/provider/desktop_assistant_provider_list_page.dart';
import 'src/presentation/provider/desktop_assistant_provider_picker_page.dart';
import 'src/presentation/provider/mobile_assistant_provider_edit_page.dart';
import 'src/presentation/provider/mobile_assistant_provider_list_page.dart';
import 'src/presentation/provider/mobile_assistant_provider_picker_page.dart';
import 'src/presentation/services/desktop_services_page.dart';
import 'src/presentation/settings/desktop_assistant_notes_page.dart';
import 'src/presentation/settings/desktop_assistant_setting_page.dart';
import 'src/presentation/settings/desktop_assistant_tools_page.dart';
import 'src/presentation/settings/desktop_memory_list_page.dart';
import 'src/presentation/settings/mobile_assistant_notes_page.dart';
import 'src/presentation/settings/mobile_assistant_setting_page.dart';
import 'src/presentation/settings/mobile_memory_list_page.dart';

export 'src/assistant_providers.dart';
export 'src/data/assistant.dart';
export 'src/data/impl/rig_assistant.dart';
export 'src/presentation/chat/desktop_assistant_page.dart';
export 'src/presentation/chat/mobile_assistant_session_list_page.dart';
export 'src/presentation/services/assistant_summary_tile.dart';
export 'src/presentation/services/desktop_services_page.dart';
export 'src/presentation/services/mobile_services_page.dart';

List<RouteBase> assistantRoutes() => [
  moodiaryRoute(
    path: AssistantSettingRoute.path,
    builder: (_, _) => const MobileAssistantSettingPage(),
  ),
  moodiaryRoute(
    path: AssistantMemoriesRoute.path,
    builder: (_, _) => const MobileMemoryListPage(),
  ),
  moodiaryRoute(
    path: AssistantNotesRoute.path,
    builder: (_, _) => const MobileAssistantNotesPage(),
  ),
  moodiaryRoute(
    path: AssistantProvidersRoute.path,
    builder: (_, _) => const MobileAssistantProviderListPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderPickerRoute.path,
    builder: (_, _) => const MobileAssistantProviderPickerPage(),
  ),
  moodiaryRoute(
    path: AssistantProviderEditRoute.path,
    builder: (_, state) => MobileAssistantProviderEditPage.fromRoute(state),
  ),
  moodiaryRoute(
    path: AssistantConversationRoute.path,
    builder: (_, state) => MobileAssistantPage.fromRoute(state),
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
