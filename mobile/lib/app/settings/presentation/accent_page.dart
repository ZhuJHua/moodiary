import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

class AccentPage extends ConsumerStatefulWidget {
  const AccentPage({super.key});

  @override
  ConsumerState<AccentPage> createState() => _AccentPageState();
}

class _AccentPageState extends ConsumerState<AccentPage> {
  late Color _seed = Color(MoodiaryKVs.themeAccentColor.get()!);

  Future<void> _pick() async {
    final picked = await MColorPicker.show(context, initialColor: _seed);
    if (picked != null) setState(() => _seed = picked);
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    MoodiaryKVs.themeAccentColor.set(_seed.toARGB32());
    MoodiaryKVs.themeAccentMode.set(ThemeAccentMode.custom.index);
    await ref.read(appSettingsControllerProvider.notifier).bumpTheme();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = resolveColorScheme(
      context.theme.brightness,
      MuiAccent.seeded(
        _seed,
        style: colorStyleOf(MoodiaryKVs.themeColorStyle.get()),
      ),
    );

    return MScaffold(
      appBar: MAppBar(
        title: Text(context.l10n.app.accentCustomTitle),
        actions: [
          MButton(
            variant: .plain,
            label: context.l10n.common.save,
            onPressed: _save,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const .fromLTRB(20, 8, 20, 32),
          children: [
            _SeedCard(seed: _seed, onTap: _pick),
            const SizedBox(height: 20),
            MSwatchRow(
              selected: _seed,
              onSelected: (color) => setState(() => _seed = color),
            ),
            _GroupLabel(context.l10n.app.accentGroupAccent),
            _TokenGrid(
              columns: 2,
              tokens: [
                (label: 'primary', color: scheme.primary, on: scheme.onPrimary),
                (
                  label: 'primaryContainer',
                  color: scheme.primaryContainer,
                  on: scheme.onPrimaryContainer,
                ),
                (
                  label: 'secondary',
                  color: scheme.secondary,
                  on: scheme.onSecondary,
                ),
                (
                  label: 'secondaryContainer',
                  color: scheme.secondaryContainer,
                  on: scheme.onSecondaryContainer,
                ),
                (
                  label: 'tertiary',
                  color: scheme.tertiary,
                  on: scheme.onTertiary,
                ),
                (
                  label: 'tertiaryContainer',
                  color: scheme.tertiaryContainer,
                  on: scheme.onTertiaryContainer,
                ),
              ],
            ),
            _GroupLabel(context.l10n.app.accentGroupSurface),
            _TokenGrid(
              columns: 4,
              tokens: [
                (label: 'surface', color: scheme.surface, on: scheme.onSurface),
                (
                  label: 'low',
                  color: scheme.surfaceContainerLow,
                  on: scheme.onSurface,
                ),
                (
                  label: 'container',
                  color: scheme.surfaceContainer,
                  on: scheme.onSurface,
                ),
                (
                  label: 'highest',
                  color: scheme.surfaceContainerHighest,
                  on: scheme.onSurface,
                ),
              ],
            ),
            _GroupLabel(context.l10n.app.accentGroupSemantic),
            _TokenGrid(
              columns: 2,
              tokens: [
                (label: 'error', color: scheme.error, on: scheme.onError),
                (
                  label: 'errorContainer',
                  color: scheme.errorContainer,
                  on: scheme.onErrorContainer,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SeedCard extends StatelessWidget {
  final Color seed;
  final VoidCallback onTap;

  const _SeedCard({required this.seed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          borderRadius: AppBorderRadius.largeBorderRadius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: MInkWell(
        borderRadius: AppBorderRadius.largeBorderRadius,
        onTap: onTap,
        child: Padding(
          padding: const .all(15),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: seed,
                  borderRadius: AppBorderRadius.mediumBorderRadius,
                  border: Border.all(color: scheme.outlineVariant),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisSize: .min,
                  children: [
                    Text(
                      context.l10n.app.accentSeed,
                      style:
                          context.theme.typography.labelSmall.onSurfaceVariant,
                    ),
                    Text(
                      hexOfColor(seed),
                      style: context.theme.typography.titleMedium.onSurface
                          .copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.pipette,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Token = ({String label, Color color, Color on});

class _TokenGrid extends StatelessWidget {
  final int columns;
  final List<_Token> tokens;

  const _TokenGrid({required this.columns, required this.tokens});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: .zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: columns == 2 ? 2.6 : 1.15,
      ),
      itemCount: tokens.length,
      itemBuilder: (context, index) {
        final token = tokens[index];
        return Container(
          padding: const .all(9),
          decoration: BoxDecoration(
            color: token.color,
            borderRadius: AppBorderRadius.smallBorderRadius,
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisAlignment: .spaceBetween,
            children: [
              Text(
                token.label,
                maxLines: 2,
                overflow: .ellipsis,
                style: context.theme.typography.labelSmall.emphasized.onSurface
                    .copyWith(color: token.on),
              ),
              Text(
                hexOfColor(token.color),
                style: context.theme.typography.labelSmall.onSurface.copyWith(
                  color: token.on,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String label;

  const _GroupLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .only(top: 22, bottom: 8),
      child: Text(
        label,
        style: context.theme.typography.labelMedium.emphasized.onSurfaceVariant
            .copyWith(letterSpacing: 0.6),
      ),
    );
  }
}
