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

  (Brightness, Color, bool)? _previewInputs;
  late MuiColors _preview;

  MuiColors _previewColors(Brightness brightness, bool highContrast) {
    final inputs = (brightness, _seed, highContrast);
    if (inputs != _previewInputs) {
      _preview = resolveColorScheme(
        brightness,
        MuiAccent.seeded(_seed),
        contrastLevel: highContrast ? 1 : 0,
      );
      _previewInputs = inputs;
    }
    return _preview;
  }

  Future<void> _pick() async {
    final picked = await MColorPicker.show(context, initialColor: _seed);
    if (picked != null) setState(() => _seed = picked);
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    MoodiaryKVs.themeAccentColor.set(_seed.toARGB32());
    MoodiaryKVs.themeAccentMode.set(AccentMode.custom.index);
    await ref.read(appSettingsControllerProvider.notifier).bumpTheme();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    const groupPadding = EdgeInsets.only(top: 22, bottom: 8);
    final scheme = _previewColors(
      context.theme.brightness,
      MediaQuery.highContrastOf(context),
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
              swatches: kAccentSwatches,
              selected: _seed,
              onSelected: (color) => setState(() => _seed = color),
            ),
            MFormSection(
              context.l10n.app.accentGroupAccent,
              padding: groupPadding,
            ),
            _TokenGrid(
              tokens: [
                ('accent', scheme.accent),
                ('onAccent', scheme.onAccent),
                ('accentHover', scheme.accentHover),
                ('accentText', scheme.accentText),
                ('accentSubtle', scheme.accentSubtle),
                ('focus', scheme.focus),
                ('selection', scheme.selection),
              ],
            ),
            MFormSection(
              context.l10n.app.accentGroupSurface,
              padding: groupPadding,
            ),
            _TokenGrid(
              tokens: [
                ('background', scheme.background),
                ('fillSubtle', scheme.fillSubtle),
                ('fill', scheme.fill),
                ('fillStrong', scheme.fillStrong),
                ('fillStronger', scheme.fillStronger),
                ('raised', scheme.raised),
                ('text', scheme.text),
                ('textMuted', scheme.textMuted),
                ('border', scheme.border),
                ('divider', scheme.divider),
              ],
            ),
            MFormSection(
              context.l10n.app.accentGroupSemantic,
              padding: groupPadding,
            ),
            _TokenGrid(
              tokens: [
                for (final status in MuiStatus.values) ...[
                  ('${status.name}.solid', scheme.status(status).solid),
                  ('${status.name}.subtle', scheme.status(status).subtle),
                  ('${status.name}.text', scheme.status(status).text),
                ],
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
          side: BorderSide(color: scheme.divider),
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
                  border: Border.all(color: scheme.divider),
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
                      style: context.theme.typography.labelSmall.textMuted,
                    ),
                    Text(
                      hexOfColor(seed),
                      style: context.theme.typography.titleMedium.text.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.pipette, size: 18, color: scheme.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokenGrid extends StatelessWidget {
  final List<(String, Color)> tokens;

  const _TokenGrid({required this.tokens});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: .zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: 70,
      ),
      itemCount: tokens.length,
      itemBuilder: (context, index) {
        final (label, color) = tokens[index];
        final foreground = MColors.readableOn(color);
        return Container(
          padding: const .all(9),
          decoration: BoxDecoration(
            color: color,
            borderRadius: AppBorderRadius.smallBorderRadius,
            border: Border.all(color: scheme.divider),
          ),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisAlignment: .spaceBetween,
            children: [
              Text(
                label,
                maxLines: 2,
                overflow: .ellipsis,
                style: context.theme.typography.labelSmall.emphasized.text
                    .copyWith(color: foreground),
              ),
              Text(
                hexOfColor(color),
                style: context.theme.typography.labelSmall.text.copyWith(
                  color: foreground,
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
