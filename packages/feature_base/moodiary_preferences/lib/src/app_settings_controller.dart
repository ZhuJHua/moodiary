import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'font_preferences.dart';

part 'app_settings_controller.freezed.dart';
part 'app_settings_controller.g.dart';

@Riverpod(keepAlive: true)
class EffectiveDensity extends _$EffectiveDensity {
  @override
  MuiDensity build() => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => const MuiDensity.pointer(),
    _ => const MuiDensity.touch(),
  };

  void update(MuiDensity density) {
    if (density != state) state = density;
  }
}

@Riverpod(keepAlive: true)
class AppSettingsController extends _$AppSettingsController {
  int _revision = 0;

  @override
  AppSettings build() {
    final density = ref.read(effectiveDensityProvider);
    ref.listen(effectiveDensityProvider, (_, next) {
      final built = ref
          .read(themeBuilderProvider)
          .buildResolvedTheme(
            systemAccentSeed: state.systemAccentSeed,
            font: state.fontConfig,
            editorFont: state.editorFont,
            density: next,
          );
      state = state.copyWith(
        lightTheme: built.lightTheme,
        darkTheme: built.darkTheme,
      );
    });
    return AppSettings(
      lightTheme: buildMuiTheme(brightness: Brightness.light, density: density),
      darkTheme: buildMuiTheme(brightness: Brightness.dark, density: density),
      themeMode: ThemeMode.values[MoodiaryKVs.themeMode.get()!],
      systemAccentSeed: null,
      fontConfig: const MuiFontConfig(),
      editorFont: null,
    );
  }

  void initFromBuilt(BuiltTheme built, {required ThemeMode themeMode}) {
    _revision++;
    final density = ref.read(effectiveDensityProvider);
    if (built.lightTheme.extension<MuiTokens>()!.density != density) {
      built = ref
          .read(themeBuilderProvider)
          .buildResolvedTheme(
            systemAccentSeed: built.systemAccentSeed,
            font: built.fontConfig,
            editorFont: built.editorFont,
            density: density,
          );
    }
    state = AppSettings(
      lightTheme: built.lightTheme,
      darkTheme: built.darkTheme,
      themeMode: themeMode,
      systemAccentSeed: built.systemAccentSeed,
      fontConfig: built.fontConfig,
      editorFont: built.editorFont,
    );
  }

  Future<void> bumpTheme() async {
    final operationRef = ref;
    final revision = ++_revision;
    final builder = ref.read(themeBuilderProvider);
    final font = await ref.read(fontRepositoryProvider).getActiveFont();
    if (!operationRef.mounted || revision != _revision) return;
    final built = await builder.buildTheme(
      customFont: font?.themeDescriptor,
      density: ref.read(effectiveDensityProvider),
    );
    if (!operationRef.mounted || revision != _revision) return;
    initFromBuilt(
      built,
      themeMode: ThemeMode.values[MoodiaryKVs.themeMode.get()!],
    );
  }
}

@freezed
abstract class AppSettings with _$AppSettings {
  const AppSettings._();

  bool get supportDynamic => systemAccentSeed != null;
  ThemeData exportTheme(
    Brightness brightness, {
    MuiDensity density = const MuiDensity.touch(),
  }) =>
      buildMuiTheme(brightness: brightness, font: fontConfig, density: density);

  const factory AppSettings({
    required ThemeData lightTheme,
    required ThemeData darkTheme,
    required ThemeMode themeMode,
    required Color? systemAccentSeed,
    required MuiFontConfig fontConfig,
    required ({String family, String path})? editorFont,
  }) = _AppSettings;
}
