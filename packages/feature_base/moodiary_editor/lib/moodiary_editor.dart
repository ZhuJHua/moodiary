library;

import 'package:moodiary_router/moodiary_router.dart';

import 'src/presentation/mobile_editor_toolbar_setting_page.dart';

export 'src/application/edit_controller.dart';
export 'src/application/recording_controller.dart';
export 'src/data/geo_repository.dart';
export 'src/data/qweather_config.dart';
export 'src/data/weather_repository.dart';
export 'src/editor/editor_widget.dart' hide editorHighlightColor;
export 'src/editor_providers.dart';
export 'src/media.dart';
export 'src/presentation/desktop_diary_settings_page.dart';
export 'src/presentation/desktop_editor_toolbar_settings_page.dart';
export 'src/presentation/editor_drop_preview.dart';
export 'src/presentation/widget/category_picker_sheet.dart';
export 'src/presentation/widget/editor_body.dart';
export 'src/presentation/widget/moodiary_editor_view.dart';
export 'src/presentation/widget/record_sheet.dart';
export 'src/presentation/widget/tag_picker_sheet.dart';
export 'src/toolbar/desktop_editor_toolbar.dart';
export 'src/toolbar/desktop_toolbar_prefs.dart';
export 'src/toolbar/editor_command.dart';
export 'src/toolbar/editor_state.dart';
export 'src/toolbar/insert_item.dart';
export 'src/toolbar/mobile_recording_chip.dart';
export 'src/toolbar/toolbar_tools.dart';

List<RouteBase> editorRoutes() => [
  moodiaryRoute(
    path: EditorToolbarSettingRoute.path,
    builder: (_, _) => const MobileEditorToolbarSettingPage(),
  ),
];
