import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

MuiAccent watchAccent(WidgetRef ref) {
  return MuiAccent.fromName(
    ref.watch(kvValueProvider(MoodiaryKVs.themeAccent)),
  );
}

extension AccentLabel on MuiAccent {
  String label(BuildContext context) => switch (this) {
    .tomato => context.l10n.app.accentTomato,
    .red => context.l10n.app.accentRed,
    .ruby => context.l10n.app.accentRuby,
    .crimson => context.l10n.app.accentCrimson,
    .pink => context.l10n.app.accentPink,
    .plum => context.l10n.app.accentPlum,
    .purple => context.l10n.app.accentPurple,
    .violet => context.l10n.app.accentViolet,
    .iris => context.l10n.app.accentIris,
    .indigo => context.l10n.app.accentIndigo,
    .blue => context.l10n.app.accentBlue,
    .cyan => context.l10n.app.accentCyan,
    .teal => context.l10n.app.accentTeal,
    .jade => context.l10n.app.accentJade,
    .green => context.l10n.app.accentGreen,
    .grass => context.l10n.app.accentGrass,
    .brown => context.l10n.app.accentBrown,
    .orange => context.l10n.app.accentOrange,
    .sky => context.l10n.app.accentSky,
    .mint => context.l10n.app.accentMint,
    .lime => context.l10n.app.accentLime,
    .yellow => context.l10n.app.accentYellow,
    .amber => context.l10n.app.accentAmber,
    .gold => context.l10n.app.accentGold,
    .bronze => context.l10n.app.accentBronze,
    .gray => context.l10n.app.accentGray,
  };
}

class AccentSheet extends ConsumerStatefulWidget {
  const AccentSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final accent = await MSheet.show<MuiAccent>(
      context,
      builder: (_) => const AccentSheet(),
    );
    if (accent == null || !context.mounted) return;
    MoodiaryKVs.themeAccent.set(accent.name);
    await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(appSettingsControllerProvider.notifier).bumpTheme();
  }

  @override
  ConsumerState<AccentSheet> createState() => _AccentSheetState();
}

class _AccentSheetState extends ConsumerState<AccentSheet> {
  late final _nodes = List.generate(
    MuiAccent.values.length,
    (_) => FocusNode(),
  );

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _focus(int index) {
    final node = _nodes[index];
    node.requestFocus();
    if (node.context case final ctx?) {
      Scrollable.ensureVisible(ctx);
    }
  }

  void _moveHorizontal(int delta) {
    final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (current < 0) return;
    _focus((current + delta) % _nodes.length);
  }

  void _moveVertical(int rowDelta, int columns) {
    final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (current < 0) return;
    final total = _nodes.length;
    final next = current + rowDelta * columns;
    if (next >= 0 && next < total) {
      _focus(next);
    } else if (rowDelta > 0 && current ~/ columns < (total - 1) ~/ columns) {
      _focus(total - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = watchAccent(ref);
    final presets = {
      for (final accent in MuiAccent.values) accent.swatch: accent,
    };
    final swatches = presets.keys.toList();
    return MSheetScaffold<MuiAccent>(
      icon: LucideIcons.palette,
      title: context.l10n.app.accentTitle,
      subtitle: selected.label(context),
      actions: [MAction(label: context.muiL10n.cancel, role: .cancel)],
      child: LayoutBuilder(
        builder: (context, constraints) {
          const spacing = 8.0;
          final density = context.theme.density;
          final swatchSize = density.mode == MuiDensityMode.pointer
              ? density.controlMd
              : density.hitTarget;
          final width = swatchSize + spacing;
          final columns = ((constraints.maxWidth + spacing) ~/ width).clamp(
            1,
            swatches.length,
          );
          final right = Directionality.of(context) == TextDirection.ltr
              ? 1
              : -1;
          return CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _moveHorizontal(-right),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _moveHorizontal(right),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _moveVertical(-1, columns),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _moveVertical(1, columns),
              const SingleActivator(LogicalKeyboardKey.home): () => _focus(0),
              const SingleActivator(LogicalKeyboardKey.end): () =>
                  _focus(_nodes.length - 1),
            },
            child: Column(
              spacing: spacing,
              children: [
                for (var start = 0; start < swatches.length; start += columns)
                  MSwatchRow(
                    swatches: swatches.sublist(
                      start,
                      math.min(start + columns, swatches.length),
                    ),
                    focusNodes: _nodes.sublist(
                      start,
                      math.min(start + columns, swatches.length),
                    ),
                    handleArrows: false,
                    selected: selected.swatch,
                    labelFor: (color) => presets[color]!.label(context),
                    onSelected: (color) =>
                        Navigator.of(context).pop(presets[color]!),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
