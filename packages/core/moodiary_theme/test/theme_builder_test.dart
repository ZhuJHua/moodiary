import 'dart:typed_data';

import 'package:dynamic_color/dynamic_color.dart' show DynamicColorPlugin;
import 'package:flutter/services.dart' show MethodCall;
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const seed = Color(0xff336699);
  final palette = Int64List(5 * 13)..[5] = seed.toARGB32();

  void expectAllDensities(BuiltTheme built, MuiDensity expected) {
    expect(built.lightTheme.density, expected);
    expect(built.darkTheme.density, expected);
    expect(built.highContrastLightTheme.density, expected);
    expect(built.highContrastDarkTheme.density, expected);
  }

  void mockDynamicColor(Future<Object?> Function(MethodCall call) handler) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DynamicColorPlugin.channel, handler);
    addTearDown(
      () =>
          messenger.setMockMethodCallHandler(DynamicColorPlugin.channel, null),
    );
  }

  test(
    'legacy mode indices and arbitrary custom seeds remain compatible',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      const custom = Color(0xff76549a);
      expect(kAccentSwatches, isNot(contains(custom)));
      MoodiaryKVs.themeAccentColor.set(custom.toARGB32());
      mockDynamicColor(
        (call) async =>
            call.method == DynamicColorPlugin.methodName ? palette : null,
      );
      final builder = ThemeBuilder();
      for (final (index, mode, accent) in [
        (0, AccentMode.neutral, const MuiAccent.neutral()),
        (1, AccentMode.system, const MuiAccent.seeded(seed)),
        (2, AccentMode.custom, const MuiAccent.seeded(custom)),
        (-1, AccentMode.neutral, const MuiAccent.neutral()),
        (3, AccentMode.neutral, const MuiAccent.neutral()),
      ]) {
        MoodiaryKVs.themeAccentMode.set(index);
        expect(AccentMode.fromIndex(index), mode);
        if (index >= 0 && index <= 2) expect(mode.index, index);
        final built = await builder.buildTheme();
        expect(built.lightTheme.colors, resolveColorScheme(.light, accent));
        expect(built.darkTheme.colors, resolveColorScheme(.dark, accent));
      }
    },
  );

  for (final (name, core, desktopAccent) in [
    ('Android primary tone 50', palette, 0xff123456),
    ('desktop accent', null, seed.toARGB32()),
    ('neutral fallback', null, null),
  ]) {
    test('system colors use the $name', () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      MoodiaryKVs.themeAccentMode.set(AccentMode.system.index);
      final calls = <String>[];
      mockDynamicColor((call) async {
        calls.add(call.method);
        return switch (call.method) {
          DynamicColorPlugin.methodName => core,
          DynamicColorPlugin.accentColorMethodName => desktopAccent,
          _ => throw UnsupportedError(call.method),
        };
      });
      final builder = ThemeBuilder();
      final built = await builder.buildTheme();
      await builder.buildTheme();
      expect(calls, [
        DynamicColorPlugin.methodName,
        if (core == null) DynamicColorPlugin.accentColorMethodName,
      ]);
      final hasColor = core != null || desktopAccent != null;
      expect(built.systemAccentSeed, hasColor ? seed : null);
      final accent = hasColor
          ? const MuiAccent.seeded(seed)
          : const MuiAccent.neutral();
      expect(built.lightTheme.colors, resolveColorScheme(.light, accent));
      expect(built.darkTheme.colors, resolveColorScheme(.dark, accent));
    });
  }

  test(
    'default ThemeBuilder uses touch density across all variants and fallback',
    () async {
      KVStore.installForTesting(MemoryKVStorage());
      addTearDown(KVStore.resetForTesting);
      mockDynamicColor((_) async => null);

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
    mockDynamicColor((_) async => null);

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

    for (final mode in AccentMode.values) {
      MoodiaryKVs.themeAccentMode.set(mode.index);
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
