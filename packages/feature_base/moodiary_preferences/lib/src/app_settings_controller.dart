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
    final built = ref.watch(themeBuilderProvider).buildFallbackTheme();
    return _settingsFromBuilt(
      built,
      themeMode: themeModeFromIndex(MoodiaryKVs.themeMode.get()),
    );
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

  MuiThemeData resolveTheme(BuildContext context) {
    final brightness = switch (themeMode) {
      .light => Brightness.light,
      .dark => Brightness.dark,
      .system => MediaQuery.platformBrightnessOf(context),
    };
    return switch ((brightness, MediaQuery.highContrastOf(context))) {
      (Brightness.light, false) => lightTheme,
      (Brightness.light, true) => highContrastLightTheme,
      (Brightness.dark, false) => darkTheme,
      (Brightness.dark, true) => highContrastDarkTheme,
    };
  }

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
    required MuiFontConfig fontConfig,
    required ({String family, String path})? editorFont,
  }) = _AppSettings;
}
