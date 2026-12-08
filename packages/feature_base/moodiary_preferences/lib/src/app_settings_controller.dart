import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'font_preferences.dart';

part 'app_settings_controller.freezed.dart';
part 'app_settings_controller.g.dart';

MThemeMode themeModeFromIndex(int? index) => switch (index) {
  1 => .light,
  2 => .dark,
  _ => .system,
};

@Riverpod(keepAlive: true)
class AppSettingsController extends _$AppSettingsController {
  int _revision = 0;

  @override
  AppSettings build() {
    final listener = AppLifecycleListener(onResume: _refreshSystemAccent);
    ref.onDispose(listener.dispose);
    final built = ref.watch(themeBuilderProvider).buildFallbackTheme();
    return _settingsFromBuilt(
      built,
      themeMode: themeModeFromIndex(MoodiaryKVs.themeMode.get()),
    );
  }

  int _refreshRevision = 0;

  Future<void> _refreshSystemAccent() async {
    final operationRef = ref;
    final revision = ++_refreshRevision;
    final seed = await ref.read(themeBuilderProvider).refreshSystemSeed();
    if (!operationRef.mounted ||
        revision != _refreshRevision ||
        seed == state.systemAccentSeed) {
      return;
    }
    if (AccentMode.fromIndex(MoodiaryKVs.themeAccentMode.get()!) == .system) {
      await bumpTheme();
    } else {
      state = state.copyWith(systemAccentSeed: seed);
    }
  }

  AppSettings _settingsFromBuilt(
    BuiltTheme built, {
    required MThemeMode themeMode,
  }) => AppSettings(
    lightTheme: built.lightTheme,
    darkTheme: built.darkTheme,
    highContrastLightTheme: built.highContrastLightTheme,
    highContrastDarkTheme: built.highContrastDarkTheme,
    themeMode: themeMode,
    systemAccentSeed: built.systemAccentSeed,
    fontConfig: built.fontConfig,
    editorFont: built.editorFont,
  );

  void initFromBuilt(BuiltTheme built, {required MThemeMode themeMode}) {
    _revision++;
    state = _settingsFromBuilt(built, themeMode: themeMode);
  }

  void setThemeMode(MThemeMode mode) {
    MoodiaryKVs.themeMode.set(mode.index);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> bumpTheme() async {
    final operationRef = ref;
    final revision = ++_revision;
    final builder = ref.read(themeBuilderProvider);
    final font = await ref.read(fontRepositoryProvider).getActiveFont();
    if (!operationRef.mounted || revision != _revision) return;
    final built = await builder.buildTheme(customFont: font?.themeDescriptor);
    if (!operationRef.mounted || revision != _revision) return;
    initFromBuilt(
      built,
      themeMode: themeModeFromIndex(MoodiaryKVs.themeMode.get()),
    );
  }
}

@freezed
abstract class AppSettings with _$AppSettings {
  const AppSettings._();

  bool get supportDynamic => systemAccentSeed != null;
  MuiThemeData exportTheme(Brightness brightness) => buildMuiTheme(
    brightness: brightness,
    font: fontConfig,
    density: const MuiDensity.touch(),
  );

  const factory AppSettings({
    required MuiThemeData lightTheme,
    required MuiThemeData darkTheme,
    required MuiThemeData highContrastLightTheme,
    required MuiThemeData highContrastDarkTheme,
    required MThemeMode themeMode,
    required Color? systemAccentSeed,
    required MuiFontConfig fontConfig,
    required ({String family, String path})? editorFont,
  }) = _AppSettings;
}
