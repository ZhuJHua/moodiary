import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

import 'navigation.dart';

/// Media is a retained section. Resolve links from the router or settings
/// into that section so the library always owns the whole workspace.
List<RouteBase> desktopMediaRoutes({bool inSettings = false}) => [
  for (final path in [MediaRoute.path, MediaDetailRoute.path])
    moodiaryRoute(
      path: path,
      builder: (_, state) => _MediaLink(state: state, inSettings: inSettings),
    ),
];

class _MediaLink extends StatefulWidget {
  const _MediaLink({required this.state, required this.inSettings});
  final GoRouterState state;
  final bool inSettings;
  @override
  State<_MediaLink> createState() => _MediaLinkState();
}

class _MediaLinkState extends State<_MediaLink> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final params = widget.state.params;
      final type =
          MediaType.values
              .where((t) => t.value == params['type'])
              .firstOrNull ??
          MediaType.image;
      final nav = DesktopScope.of(context);
      if (widget.inSettings) {
        Navigator.of(context, rootNavigator: true).pop();
      } else {
        const DiaryHomeRoute().go(context);
      }
      nav.showMedia(
        type,
        params['diary_id'] as String?,
        params['name'] as String?,
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Center(child: MSpinner());
}
