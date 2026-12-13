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

  test('ThemeBuilder propagates density across variants while keeping exportTheme touch', () async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);

    final defaultBuilder = ThemeBuilder();
    expectAllDensities(
      defaultBuilder.buildFallbackTheme(),
      const MuiDensity.touch(),
    );
    expectAllDensities(
      await defaultBuilder.buildTheme(),
      const MuiDensity.touch(),
    );

    final pointerBuilder = ThemeBuilder(density: const MuiDensity.pointer());
    final fallback = pointerBuilder.buildFallbackTheme();
    expectAllDensities(fallback, const MuiDensity.pointer());
    expect(
      fallback.exportTheme(Brightness.light).density,
      const MuiDensity.touch(),
    );

    MoodiaryKVs.themeAccent.set(MuiAccent.blue.name);
    final built = await pointerBuilder.buildTheme();
    expectAllDensities(built, const MuiDensity.pointer());
    expect(
      built.exportTheme(Brightness.dark).density,
      const MuiDensity.touch(),
    );
  });
}
