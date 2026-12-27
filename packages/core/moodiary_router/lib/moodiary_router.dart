library;

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:mui/mui.dart' show MPage;

export 'package:go_router/go_router.dart';

export 'src/route_observer.dart';
export 'src/route_toast_host.dart';

GoRoute moodiaryRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
  bool allowSnapshotting = true,
}) => GoRoute(
  path: path,
  pageBuilder: (_, state) => moodiaryPage(
    state,
    builder: builder,
    allowSnapshotting: allowSnapshotting,
  ),
);

MPage<Object?> moodiaryPage(
  GoRouterState state, {
  required GoRouterWidgetBuilder builder,
  bool allowSnapshotting = true,
}) => MPage<Object?>(
  key: state.pageKey,
  name: state.name ?? state.path,
  restorationId: state.pageKey.value,
  allowSnapshotting: allowSnapshotting,
  child: Builder(builder: (context) => builder(context, state)),
);

abstract class MoodiaryRouteBase {
  final String location;

  const MoodiaryRouteBase(this.location);

  Map<String, dynamic>? get params => null;
}

extension MoodiaryRouteNav on MoodiaryRouteBase {
  Future<T?> push<T extends Object?>(BuildContext context) =>
      context.push<T>(location, extra: params);

  void go(BuildContext context) => context.go(location, extra: params);

  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location, extra: params);

  void replace(BuildContext context) =>
      context.replace(location, extra: params);
}

extension MoodiaryGoRouterNav on GoRouter {
  Future<T?> pushRoute<T extends Object?>(MoodiaryRouteBase route) =>
      push<T>(route.location, extra: route.params);
}

extension MoodiaryRouteState on GoRouterState {
  Map<String, dynamic> get params => switch (extra) {
    final Map<String, dynamic> map => map,
    _ => const {},
  };
}

bool isGateRoute(String path) =>
    path == EditorMigrationRoute.path || path == LockRoute.path;

class DiaryHomeRoute extends MoodiaryRouteBase {
  static const String path = '/';

  const DiaryHomeRoute() : super(path);
}

class DiaryRoute extends MoodiaryRouteBase {
  static const String path = '/diary';

  final String diaryId;
  final bool edit;

  const DiaryRoute({required this.diaryId, this.edit = false}) : super(path);

  @override
  Map<String, dynamic> get params => {'diary_id': diaryId, 'edit': edit};
}

class NewDiaryRoute extends MoodiaryRouteBase {
  static const String path = '/diary-new';

  final String? categoryId;

  const NewDiaryRoute({this.categoryId}) : super(path);

  @override
  Map<String, dynamic> get params => {'category_id': categoryId, 'edit': true};
}

class ShareRoute extends MoodiaryRouteBase {
  static const String path = '/share';

  final String? diaryId;

  const ShareRoute({this.diaryId}) : super(path);

  @override
  Map<String, dynamic> get params => {'diary_id': diaryId};
}

class LockRoute extends MoodiaryRouteBase {
  static const String path = '/lock';

  final String? lockType;

  const LockRoute({this.lockType}) : super(path);

  @override
  Map<String, dynamic> get params => {'lock_type': lockType};
}

class RecycleRoute extends MoodiaryRouteBase {
  static const String path = '/recycle';

  const RecycleRoute() : super(path);
}

class DiarySearchRoute extends MoodiaryRouteBase {
  static const String path = '/search';

  const DiarySearchRoute() : super(path);
}

class DiaryManagerRoute extends MoodiaryRouteBase {
  static const String path = '/diary_manager';

  const DiaryManagerRoute() : super(path);
}

class CategoryManagerRoute extends MoodiaryRouteBase {
  static const String path = '/category_manager';

  const CategoryManagerRoute() : super(path);
}

class TagManagerRoute extends MoodiaryRouteBase {
  static const String path = '/tag_manager';

  /// From the Me tab, tapping a tag must not change the hidden home filter.
  final bool manageOnly;

  const TagManagerRoute({this.manageOnly = false}) : super(path);

  @override
  Map<String, dynamic>? get params => manageOnly ? {'manage_only': true} : null;
}

class PlaceManagerRoute extends MoodiaryRouteBase {
  static const String path = '/place_manager';

  const PlaceManagerRoute() : super(path);
}

class MapRoute extends MoodiaryRouteBase {
  static const String path = '/map';

  const MapRoute() : super(path);
}

class MediaRoute extends MoodiaryRouteBase {
  static const String path = '/media';

  final String? type;

  const MediaRoute({this.type}) : super(path);

  @override
  Map<String, dynamic>? get params => type == null ? null : {'type': type};
}

class MediaDetailRoute extends MoodiaryRouteBase {
  static const path = '/media/detail';

  final String type;
  final String name;
  final String? diaryId;
  final String? label;
  final int date;

  const MediaDetailRoute({
    required this.type,
    required this.name,
    this.diaryId,
    this.label,
    required this.date,
  }) : super(path);

  @override
  Map<String, dynamic> get params => {
    'type': type,
    'name': name,
    'diary_id': diaryId,
    'label': label,
    'date': date,
  };
}

class MoodInsightsRoute extends MoodiaryRouteBase {
  static const path = '/mood-insights';
  const MoodInsightsRoute() : super(path);
}

class CalendarRoute extends MoodiaryRouteBase {
  static const String path = '/calendar';

  const CalendarRoute() : super(path);
}

class DiaryGraphRoute extends MoodiaryRouteBase {
  static const String path = '/graph';

  final String? diaryId;

  const DiaryGraphRoute({this.diaryId}) : super(path);

  @override
  Map<String, dynamic> get params => {'diary_id': diaryId};
}

class GeneralRoute extends MoodiaryRouteBase {
  static const path = '/setting/general';
  const GeneralRoute() : super(path);
}

class AppearanceRoute extends MoodiaryRouteBase {
  static const path = '/setting/appearance';
  const AppearanceRoute() : super(path);
}

class PrivacyRoute extends MoodiaryRouteBase {
  static const path = '/setting/privacy';
  const PrivacyRoute() : super(path);
}

class SettingRoute extends MoodiaryRouteBase {
  static const String path = '/setting';

  const SettingRoute() : super(path);
}

class LicensesRoute extends MoodiaryRouteBase {
  static const path = '/setting/about/licenses';
  const LicensesRoute({required this.version}) : super(path);
  final String version;

  @override
  Map<String, dynamic> get params => {'version': version};
}

class ReminderRoute extends MoodiaryRouteBase {
  static const String path = '/setting/reminder';
  const ReminderRoute() : super(path);
}

class EditorMigrationRoute extends MoodiaryRouteBase {
  static const String path = '/migration';

  const EditorMigrationRoute() : super(path);
}

class EditorToolbarSettingRoute extends MoodiaryRouteBase {
  static const String path = '/setting/editor_toolbar';

  const EditorToolbarSettingRoute() : super(path);
}

class BackupSyncRoute extends MoodiaryRouteBase {
  static const String path = '/setting/backup_sync';

  const BackupSyncRoute() : super(path);
}

class ExportRoute extends MoodiaryRouteBase {
  static const String path = '/setting/export';

  const ExportRoute() : super(path);
}

class ExportFormatRoute extends MoodiaryRouteBase {
  static const String path = '/setting/export/format';

  final String format;

  const ExportFormatRoute({required this.format}) : super(path);

  @override
  Map<String, dynamic> get params => {'format': format};
}

class ImportMarkdownRoute extends MoodiaryRouteBase {
  static const String path = '/setting/export/import-markdown';

  const ImportMarkdownRoute({this.filePath, this.filePaths}) : super(path);
  final List<String>? filePaths;
  final String? filePath;
  @override
  Map<String, dynamic> get params => {
    if (filePaths != null) 'file_paths': jsonEncode(filePaths),
    if (filePath != null) 'file_path': filePath,
  };
}

class SyncLogRoute extends MoodiaryRouteBase {
  static const String path = '/sync_log';

  const SyncLogRoute() : super(path);
}

class LanSendRoute extends MoodiaryRouteBase {
  static const String path = '/lan/send';

  const LanSendRoute() : super(path);
}

class LanReceiveRoute extends MoodiaryRouteBase {
  static const String path = '/lan/receive';

  const LanReceiveRoute() : super(path);
}

class AssistantSettingRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant_setting';

  const AssistantSettingRoute() : super(path);
}

class AssistantMemoriesRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/memories';

  const AssistantMemoriesRoute() : super(path);
}

class AssistantNotesRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/notes';

  const AssistantNotesRoute() : super(path);
}

class AssistantToolsRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/tools';

  const AssistantToolsRoute() : super(path);
}

class AssistantConversationRoute extends MoodiaryRouteBase {
  static const String path = '/assistant/conversation';

  final String? sessionId;

  final String? title;

  final String? citedDiaryId;

  const AssistantConversationRoute({
    this.sessionId,
    this.title,
    this.citedDiaryId,
  }) : super(path);

  @override
  Map<String, dynamic> get params => {
    'session_id': sessionId,
    'title': title,
    'cited_diary_id': citedDiaryId,
  };
}

class LocalModelsRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/local_models';

  const LocalModelsRoute() : super(path);
}

class AssistantProvidersRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/providers';

  const AssistantProvidersRoute() : super(path);
}

class AssistantProviderPickerRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/provider_picker';

  const AssistantProviderPickerRoute() : super(path);
}

class AssistantProviderEditRoute extends MoodiaryRouteBase {
  static const String path = '/setting/assistant/provider_edit';

  final String? id;
  final String? presetId;

  const AssistantProviderEditRoute({this.id, this.presetId}) : super(path);

  @override
  Map<String, dynamic> get params => {'id': id, 'preset_id': presetId};
}

class McpRoute extends MoodiaryRouteBase {
  static const String path = '/setting/mcp';

  const McpRoute() : super(path);
}

class FontRoute extends MoodiaryRouteBase {
  static const String path = '/setting/font';

  const FontRoute() : super(path);
}

class AccentRoute extends MoodiaryRouteBase {
  static const String path = '/setting/accent';

  const AccentRoute() : super(path);
}

class ServicesRoute extends MoodiaryRouteBase {
  static const String path = '/setting/services';

  const ServicesRoute() : super(path);
}

class StorageRoute extends MoodiaryRouteBase {
  static const String path = '/setting/storage';
  const StorageRoute() : super(path);
}

class AboutRoute extends MoodiaryRouteBase {
  static const String path = '/setting/about';

  const AboutRoute() : super(path);
}

class DiarySettingRoute extends MoodiaryRouteBase {
  static const String path = '/setting/diary_setting';

  const DiarySettingRoute() : super(path);
}
