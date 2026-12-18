import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'settings_page.dart';

class DesktopAppearanceSettingsPage extends ConsumerWidget {
  const DesktopAppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final theme = context.theme;
    final accent = watchAccent(ref);
    final font = ref.watch(kvValueProvider(MoodiaryKVs.customFont));
    final palette = MoodPalette.fromName(
      ref.watch(kvValueProvider(MoodiaryKVs.moodPalette)),
    );
    final code = ref.watch(kvValueProvider(MoodiaryKVs.language));
    return DesktopSettingsPage(
      title: t.desktop.settingsAppearance,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: t.app.sectionDisplay,
          children: [
            MListTile.select<MThemeMode>(
              title: t.app.themeMode,
              value: ref.watch(
                appSettingsControllerProvider.select((s) => s.themeMode),
              ),
              options: [
                MSelectOption(value: .system, label: t.app.themeModeSystem),
                MSelectOption(value: .light, label: t.app.themeModeLight),
                MSelectOption(value: .dark, label: t.app.themeModeDark),
              ],
              onChanged: ref
                  .read(appSettingsControllerProvider.notifier)
                  .setThemeMode,
            ),
            SettingsLink(
              title: t.app.accentTitle,
              color: accent.swatch,
              value: accent.label(context),
              onTap: () => const AccentRoute().push(context),
            ),
            SettingsLink(
              title: t.app.fontStyle,
              value: font.isEmpty ? t.desktop.defaultFont : font,
              onTap: () => const FontRoute().push(context),
            ),
            MListTile(
              title: t.app.moodColors,
              trailing: Row(
                mainAxisSize: .min,
                spacing: 4,
                children: [
                  for (final mood in DiaryMood.values)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: .circle,
                        color: palette.color(mood, theme.colors),
                      ),
                    ),
                  const SizedBox(width: 8),
                  MSelect<MoodPalette>(
                    value: palette,
                    options: [
                      for (final item in MoodPalette.values)
                        MSelectOption(value: item, label: item.label(context)),
                    ],
                    onChanged: (item) => MoodiaryKVs.moodPalette.set(item.name),
                  ),
                ],
              ),
            ),
          ],
        ),
        MSliverSettingGroup(
          title: t.app.language,
          children: [
            MListTile.select<Language>(
              title: t.desktop.appLanguage,
              value: Language.values.firstWhere(
                (e) => e.languageCode == code,
                orElse: () => .system,
              ),
              options: [
                for (final lang in Language.values)
                  MSelectOption(value: lang, label: lang.label(context)),
              ],
              onChanged: (lang) {
                MoodiaryKVs.language.set(lang.languageCode);
                unawaited(applyStoredLanguage());
              },
            ),
          ],
        ),
      ],
    );
  }
}

class DesktopAccentSettingsPage extends ConsumerStatefulWidget {
  const DesktopAccentSettingsPage({super.key});

  @override
  ConsumerState<DesktopAccentSettingsPage> createState() =>
      _DesktopAccentSettingsPageState();
}

class _DesktopAccentSettingsPageState
    extends ConsumerState<DesktopAccentSettingsPage> {
  Brightness? _previewBrightness;
  bool _previewSwitch = true;

  void _select(MuiAccent accent) {
    if (MoodiaryKVs.themeAccent.get() == accent.name) return;
    MoodiaryKVs.themeAccent.set(accent.name);
    unawaited(ref.read(appSettingsControllerProvider.notifier).bumpTheme());
  }

  void _togglePreviewBrightness(Brightness currentBrightness) {
    final showing = _previewBrightness ?? currentBrightness;
    final next = showing == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    setState(() {
      _previewBrightness = next == currentBrightness ? null : next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final selected = watchAccent(ref);
    final effectiveBrightness = _previewBrightness ?? theme.brightness;
    final flipped = effectiveBrightness != theme.brightness;
    final previewTheme = buildMuiTheme(
      brightness: effectiveBrightness,
      accent: selected,
      font: theme.font,
      density: theme.density,
      contrastLevel: MediaQuery.highContrastOf(context) ? 1 : 0,
      platform: theme.platform,
    );

    final presets = {
      MuiAccent.gray.swatch: MuiAccent.gray,
      for (final accent in MuiAccent.values) accent.swatch: accent,
    };

    final t = context.l10n;
    return DesktopSettingsPage(
      title: t.app.accentTitle,
      parents: [t.desktop.settingsAppearance],
      slivers: [
        SliverToBoxAdapter(
          child: AnimatedMuiTheme(
            data: previewTheme,
            child: AccentPreview(
              flat: true,
              accent: selected,
              flipped: flipped,
              switchValue: _previewSwitch,
              onSwitchChanged: (value) =>
                  setState(() => _previewSwitch = value),
              onToggleBrightness: () =>
                  _togglePreviewBrightness(theme.brightness),
            ),
          ),
        ),
        MSliverSettingGroup(
          title: t.desktop.presets,
          trailing: Text(
            t.desktop.pairedGray(color: selected.label(context)),
            style: theme.typography.bodySmall.textMuted,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: MSwatchGrid(
                spacing: 20,
                swatches: presets.keys.toList(),
                selected: selected.swatch,
                labelFor: (color) => presets[color]!.label(context),
                onSelected: (color) => _select(presets[color]!),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class DesktopFontSettingsPage extends ConsumerWidget {
  const DesktopFontSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final theme = context.theme;
    final current = ref.watch(kvValueProvider(MoodiaryKVs.customFont));
    final fonts = ref.watch(fontControllerProvider);
    final controller = ref.read(fontControllerProvider.notifier);
    return DesktopSettingsPage(
      title: t.app.fontStyle,
      parents: [t.desktop.settingsAppearance],
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: t.app.fontTitle,
          trailing: Text(
            t.desktop.fontFiles,
            style: theme.typography.bodySmall.textMuted,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GridView.count(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 86,
                children: [
                  _FontCell(
                    label: t.app.fontSystem,
                    selected: current.isEmpty,
                    onPressed: () => controller.setActive(null),
                  ),
                  for (final font in fonts.value ?? const <Font>[])
                    _FontCell(
                      label: font.fontFamily,
                      font: font,
                      selected: current == font.fontFamily,
                      onPressed: () => controller.setActive(font),
                      onDelete: () => _confirmDelete(context, ref, font),
                    ),
                  _FontCell(
                    label: t.app.fontAdd,
                    add: true,
                    onPressed: () async {
                      final error = await controller.addFont();
                      if (error != null && error.isNotEmpty) {
                        toast.error(message: error);
                      }
                    },
                  ),
                ],
              ),
            ),
            if (fonts.hasError) Text(t.common.loadFailed),
          ],
        ),
        MSliverSettingGroup(
          title: t.app.fontPreview,
          trailing: Text(
            t.desktop.fontScale,
            style: theme.typography.bodySmall.textMuted,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Preview(fontFamily: current),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Font font,
  ) async {
    final ok = await MAlert.confirm(
      context,
      title: l10n.app.fontDeleteTitle,
      message: l10n.app.fontDeleteMessage(name: font.fontFamily),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!ok || !context.mounted) return;
    await ref.read(fontControllerProvider.notifier).removeFont(font);
  }
}

class _FontCell extends StatefulWidget {
  const _FontCell({
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.add = false,
    this.font,
    this.onDelete,
  });
  final String label;
  final bool selected, add;
  final Font? font;
  final VoidCallback onPressed;
  final VoidCallback? onDelete;

  @override
  State<_FontCell> createState() => _FontCellState();
}

class _FontCellState extends State<_FontCell> {
  bool hovered = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final type = theme.typography;
    return Focus(
      canRequestFocus: false,
      onFocusChange: (v) => setState(() => focused = v),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: Semantics(
          selected: widget.selected,
          child: MInkWell(
            borderRadius: theme.containerBorderRadius(.group),
            backgroundColor: widget.selected
                ? colors.selected
                : colors.fillSubtle,
            hoverColor: colors.fill,
            onTap: widget.onPressed,
            onSecondaryTapAt: widget.onDelete == null
                ? null
                : (point) => MMenu.showAt(
                    context,
                    point,
                    entries: [
                      MMenuEntry(
                        value: widget.font,
                        label: context.l10n.app.fontDeleteTitle,
                        icon: LucideIcons.trash2,
                        isDestructive: true,
                        onSelected: widget.onDelete,
                      ),
                    ],
                  ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      if (widget.add)
                        Icon(LucideIcons.plus, color: colors.textMuted)
                      else
                        Text(
                          'Aa',
                          style: type.headlineLarge.text.copyWith(
                            fontFamily: widget.font?.fontFamily,
                          ),
                        ),
                      Text(
                        widget.label,
                        style: widget.selected
                            ? type.bodySmall.emphasized.onSelected
                            : type.bodySmall.text,
                        maxLines: 1,
                        overflow: .ellipsis,
                      ),
                    ],
                  ),
                ),
                if (widget.font != null)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: (hovered || focused)
                        ? MIconButton(
                            diameter: 22,
                            tooltip: context.l10n.app.fontDeleteTitle,
                            icon: const Icon(LucideIcons.trash2, size: 14),
                            onPressed: widget.onDelete,
                          )
                        : widget.font!.fontWghtAxisMap.isNotEmpty
                        ? MTag(
                            label: context.l10n.app.fontVariable,
                            tone: .inverse,
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final String fontFamily;

  const _Preview({required this.fontFamily});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final family = fontFamily.isEmpty ? null : fontFamily;
    final font = MuiFontConfig(family: family, wghtAxis: theme.font.wghtAxis);
    final typography = theme.typography.copyWith(font: font);
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text(
          context.l10n.app.fontPreviewTitle,
          style: typography.headlineSmall.emphasized.text,
        ),
        const SizedBox(height: 8),
        Text(context.l10n.desktop.fontSample, style: typography.bodyLarge.text),
      ],
    );
  }
}
