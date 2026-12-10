import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  void expectAllDensities(BuiltTheme built, MuiDensity expected) {
    expect(built.lightTheme.density, expected);
    expect(built.darkTheme.density, expected);
    expect(built.highContrastLightTheme.density, expected);
    expect(built.highContrastDarkTheme.density, expected);
  }

  test(
    'persisted preset names select the accent and unknown names use gray',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      final builder = ThemeBuilder();
      for (final (name, accent) in [
        (null, MuiAccent.gray),
        ('amber', MuiAccent.amber),
        ('invalid', MuiAccent.gray),
      ]) {
        if (name != null) MoodiaryKVs.themeAccent.set(name);
        final built = await builder.buildTheme();
        expect(built.lightTheme.colors, resolveColorScheme(.light, accent));
        expect(built.darkTheme.colors, resolveColorScheme(.dark, accent));
      }
    },
  );

  test(
    'default ThemeBuilder uses touch density across all variants and fallback',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);

      for (final builder in [ThemeBuilder(), ThemeBuilder(density: null)]) {
        expect(builder.density, const MuiDensity.touch());
        expectAllDensities(
          builder.buildFallbackTheme(),
          const MuiDensity.touch(),
        );
        final built = await builder.buildTheme();
        expectAllDensities(built, const MuiDensity.touch());
      }
    },
  );

  test('pointer ThemeBuilder propagates pointer density across all 4 variants '
      'while keeping exportTheme on touch density', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);

    final builder = ThemeBuilder(density: const MuiDensity.pointer());
    expect(builder.density, const MuiDensity.pointer());

    final fallback = builder.buildFallbackTheme();
    expectAllDensities(fallback, const MuiDensity.pointer());
    expect(
      fallback.exportTheme(Brightness.light).density,
      const MuiDensity.touch(),
    );
    expect(
      fallback.exportTheme(Brightness.dark).density,
      const MuiDensity.touch(),
    );

    for (final accent in MuiAccent.values) {
      MoodiaryKVs.themeAccent.set(accent.name);
      final built = await builder.buildTheme();
      expectAllDensities(built, const MuiDensity.pointer());
      expect(
        built.lightTheme.density.controlMd,
        const MuiDensity.pointer().controlMd,
      );
      expect(
        built.exportTheme(Brightness.light).density,
        const MuiDensity.touch(),
      );
      expect(
        built.exportTheme(Brightness.dark).density,
        const MuiDensity.touch(),
      );
    }
  });
}
