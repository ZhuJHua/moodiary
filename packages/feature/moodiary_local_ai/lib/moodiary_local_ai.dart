library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/desktop_local_models_page.dart';

export 'src/assistant/device_assistant.dart';
export 'src/local_ai_startup.dart';
export 'src/models/inference.dart';
export 'src/models/inference_request.dart';
export 'src/models/model_store.dart';
export 'src/presentation/desktop_search_settings.dart';
export 'src/presentation/local_model_starter.dart';
export 'src/search/semantic_providers.dart';

List<RouteBase> desktopLocalAiRoutes() => [
  moodiaryRoute(
    path: LocalModelsRoute.path,
    builder: (_, _) => const DesktopLocalModelsPage(),
  ),
];
