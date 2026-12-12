import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class FontPage extends ConsumerStatefulWidget {
  const FontPage({super.key});

  @override
  ConsumerState<FontPage> createState() => _FontPageState();
}

class _FontPageState extends ConsumerState<FontPage> {
  @override
  Widget build(BuildContext context) {
    final currentFamily = ref.watch(kvValueProvider(MoodiaryKVs.customFont));
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.fontTitle)),
      body: ListView(
        padding: const .all(8),
        children: [
          MListHeader(
            title: context.l10n.app.fontTitle,
            subtitle: context.l10n.app.fontImportSubtitle,
          ),
          MSurface(
            child: Padding(
              padding: const .symmetric(vertical: 16),
              child: _FontPicker(currentFamily: currentFamily),
            ),
          ),
          const SizedBox(height: 4),
          MListHeader(
            title: context.l10n.app.fontPreview,
            subtitle: context.l10n.app.fontPreviewSubtitle,
          ),
          MSurface(
            child: Padding(
              padding: const .all(16),
              child: _Preview(fontFamily: currentFamily),
            ),
          ),
        ],
      ),
    );
  }
}

class _FontPicker extends ConsumerWidget {
  final String currentFamily;

  const _FontPicker({required this.currentFamily});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncFonts = ref.watch(fontControllerProvider);
    return SingleChildScrollView(
      scrollDirection: .horizontal,
      padding: const .symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: .start,
        spacing: 12,
        children: [
          _FontCard(
            label: context.l10n.app.fontSystem,
            family: '',
            selected: currentFamily.isEmpty,
            onTap: () =>
                ref.read(fontControllerProvider.notifier).setActive(null),
          ),
          ...asyncFonts.maybeWhen(
            data: (fonts) => fonts.map(
              (f) => _FontCard(
                label: f.fontFamily,
                family: f.fontFamily,
                isVariable: f.fontWghtAxisMap.isNotEmpty,
                selected: currentFamily == f.fontFamily,
                onTap: () =>
                    ref.read(fontControllerProvider.notifier).setActive(f),
                onLongPress: () => _confirmDelete(context, ref, f),
              ),
            ),
            orElse: () => <Widget>[],
          ),
          _AddFontCard(
            onTap: () async {
              final result = await ref
                  .read(fontControllerProvider.notifier)
                  .addFont();
              if (result == null || result.isEmpty) return;
              toast.error(message: result);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Font font,
  ) async {
    HapticFeedback.selectionClick();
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

class _FontCard extends StatelessWidget {
  final String label;
  final String family;
  final bool selected;
  final bool isVariable;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _FontCard({
    required this.label,
    required this.family,
    required this.selected,
    this.isVariable = false,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(theme.density.controlMd),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onLongPress,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: MuiShape.decoration(
              borderRadius: radius,
              color: selected ? scheme.selected : scheme.fill,
              side: BorderSide(
                color: scheme.accentText.withValues(alpha: selected ? 1 : 0),
                width: 2,
              ),
            ),
            width: 72,
            height: 72,
            child: MClip(
              borderRadius: radius,
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      'Aa',
                      style:
                          (selected
                                  ? theme.typography.headlineMedium.onSelected
                                  : theme.typography.headlineMedium.text)
                              .copyWith(
                                fontFamily: family.isEmpty ? null : family,
                              ),
                    ),
                  ),
                  if (isVariable)
                    Positioned(
                      top: 4,
                      left: 4,
                      right: 4,
                      child: Align(
                        alignment: .centerRight,
                        child: MTag(
                          label: context.l10n.app.fontVariable,
                          tone: .inverse,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 72,
          child: Center(
            child: AdaptiveText(
              label,
              style: selected
                  ? context.theme.typography.labelSmall.emphasized.text
                  : context.theme.typography.labelSmall.textMuted,
              maxWidth: 72,
            ),
          ),
        ),
      ],
    );
  }
}

class _AddFontCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AddFontCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(theme.density.controlMd),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox.square(
            dimension: 72,
            child: DecoratedBox(
              decoration: MuiShape.decoration(
                borderRadius: radius,
                color: scheme.fill,
              ),
              child: MClip(
                borderRadius: radius,
                child: Center(
                  child: Icon(LucideIcons.plus, color: scheme.textMuted),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 72,
          child: Center(
            child: AdaptiveText(
              context.l10n.app.fontAdd,
              style: context.theme.typography.labelSmall.textMuted,
              maxWidth: 72,
            ),
          ),
        ),
      ],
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
          style: typography.titleLarge.text.copyWith(height: 2),
        ),
        const SizedBox(height: 8),
        Text(
          context.l10n.app.fontPreviewText,
          style: typography.bodyMedium.text.copyWith(height: 2),
        ),
      ],
    );
  }
}
