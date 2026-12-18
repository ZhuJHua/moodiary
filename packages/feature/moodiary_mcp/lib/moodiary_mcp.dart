library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/mcp_page.dart';

export 'src/presentation/mcp_page.dart';
export 'src/service/mcp_keep_alive.dart';
export 'src/service/mcp_service.dart';
export 'src/service/mcp_startup.dart';

List<RouteBase> mcpRoutes() => [
  moodiaryRoute(path: McpRoute.path, builder: (_, _) => const McpPage()),
];

List<RouteBase> desktopMcpRoutes() => [
  moodiaryRoute(path: McpRoute.path, builder: (_, _) => const DesktopMcpPage()),
];
