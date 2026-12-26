import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data_repair.dart';
import 'storage_bar.dart';
import 'storage_controller.dart';
import 'storage_palette.dart';
import 'storage_size.dart';
import 'storage_widgets.dart';

class DesktopStoragePage extends ConsumerWidget {
  const DesktopStoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = StorageViewState.watch(ref);
    final items = state.items;
    final selected = state.selected;
    final label = state.actionLabel(context);

    final theme = context.theme;
    return DesktopSettingsPage(
      title: context.l10n.storage.title,
      action: MButton(
        label: theme.platform == TargetPlatform.windows
            ? context.l10n.storage.showInExplorer
            : context.l10n.storage.showInFinder,
        variant: .neutral,
        icon: const Icon(LucideIcons.folderOpen, size: 16),
        onPressed: () async {
          try {
            if (await launchUrl(
              Uri.directory(PlatformService.get().applicationSupportPath),
            )) {
              return;
            }
          } catch (_) {}
          toast.error(message: l10n.common.openFailed);
        },
      ),
      slivers: [
        SliverToBoxAdapter(child: _DesktopOverview(state: state)),
        if (state.hasError)
          SliverToBoxAdapter(
            child: MCallout(
              level: .error,
              message: context.l10n.storage.failed,
              actionLabel: context.l10n.storage.retry,
              onAction: () => ref.invalidate(storageReportProvider),
            ),
          ),
        for (final safety in ReclaimSafety.values)
          if (state.scanning || items.any((item) => item.safety == safety))
            SliverOpacity(
              opacity: state.scanning ? theme.states.disabledOpacity : 1,
              sliver: MSliverSettingGroup(
                title: safety == .safe
                    ? context.l10n.storage.recommended
                    : context.l10n.storage.careful,
                children: [
                  if (state.scanning)
                    MListTile(
                      title: safety == .safe
                          ? context.l10n.storage.cache
                          : context.l10n.storage.unusedMedia,
                      subtitle: safety == .safe
                          ? '${context.l10n.storage.counting}…'
                          : context.l10n.storage.checkMedia,
                      trailing: const MSelectMark(selected: false),
                    )
                  else
                    for (final item in items.where(
                      (item) => item.safety == safety,
                    ))
                      StorageReclaimTile(item: item, state: state),
                ],
              ),
            ),
        MSliverSettingGroup(
          title: context.l10n.app.sectionData,
          children: [
            MListTile(
              title: context.l10n.app.repairTitle,
              subtitle: context.l10n.app.repairSubtitle,
              trailing: MButton(
                variant: .neutral,
                label: context.l10n.app.repairStart,
                onPressed: () => repairDiaryData(context, ref),
              ),
            ),
          ],
        ),
      ],
      footer: DesktopSettingsFooter(
        summary: Text(
          state.scanning
              ? context.l10n.storage.scanPending
              : selected.isEmpty
              ? label
              : context.l10n.storage.selectedSummary(
                  count: selected.length,
                  size: storageSize(state.selectedBytes),
                ),
          style: theme.typography.bodySmall.textMuted,
        ),
        actions: [
          MButton(
            busy: state.cleaning,
            label: selected.isEmpty && !state.scanning
                ? context.l10n.storage.confirm
                : label,
            onPressed: selected.isEmpty
                ? null
                : () => cleanStorage(context, ref, state),
          ),
        ],
      ),
    );
  }
}

class _DesktopOverview extends ConsumerWidget {
  final StorageViewState state;
  const _DesktopOverview({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final progress = state.progress;
    final values = [
      for (final areas in desktopStorageAreas)
        areas.fold(0, (sum, a) => sum + (progress?.bytes[a] ?? 0)).toDouble(),
    ];
    final current = progress == null
        ? 0
        : desktopStorageAreas.indexWhere(
            (areas) => areas.contains(progress.area),
          );

    final colors = StoragePalette.of(context);
    final modelsSupported = ref.watch(localAssistantProvider) != null;
    final type = theme.typography;
    final muted = type.bodySmall.textMuted;
    final cellRadius = BorderRadius.circular(MuiRadius.forHeight(24));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        spacing: 12,
        crossAxisAlignment: .stretch,
        children: [
          Row(
            crossAxisAlignment: .baseline,
            textBaseline: .alphabetic,
            spacing: 8,
            children: [
              Text(context.l10n.storage.used, style: muted),
              Text(
                '${storageSize(progress?.total ?? 0)}${state.scanning ? '…' : ''}',
                style: type.headlineSmall.emphasized.text.tabular,
              ),
              const Spacer(),
              Text(context.l10n.storage.reclaimable, style: muted),
              Text(
                '${storageSize(state.reclaimableBytes)}${state.scanning ? '…' : ''}',
                style: type.titleMedium.text.tabular,
              ),
            ],
          ),
          SizedBox(
            height: 8,
            child: StorageBar(
              values: values,
              colors: colors,
              scanning: state.scanning,
            ),
          ),
          if (state.scanning)
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.storage.scanning(
                      area: storageAreaName(context, current < 0 ? 3 : current),
                    ),
                    style: muted,
                  ),
                ),
                Text(
                  context.l10n.storage.scanFiles(count: progress?.files ?? 0),
                  style: muted,
                ),
              ],
            ),
          GridView.count(
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisExtent: 24,
            mainAxisSpacing: 4,
            crossAxisSpacing: 20,
            children: [
              for (final i in [0, 1, 2, 6, 4, 5, 3])
                Builder(
                  builder: (context) {
                    final done =
                        progress != null &&
                        desktopStorageAreas[i].every(progress.done.contains);
                    final value = values[i];
                    final route = switch (i) {
                      4 => const FontRoute(),
                      6 when modelsSupported => const LocalModelsRoute(),
                      _ => null,
                    };
                    final cell = Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        spacing: 6,
                        children: [
                          StorageSwatch(color: colors[i]),
                          Expanded(
                            child: Text(
                              storageAreaName(context, i),
                              maxLines: 1,
                              overflow: .ellipsis,
                              style: muted,
                            ),
                          ),
                          Text(
                            !done && value == 0
                                ? '…'
                                : '${storageSize(value)}${done ? '' : '…'}',
                            style: type.bodySmall.text.tabular,
                          ),
                          if (route != null)
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: theme.colors.textMuted,
                            ),
                        ],
                      ),
                    );
                    return route == null
                        ? cell
                        : MInkWell(
                            borderRadius: cellRadius,
                            backgroundColor: MColors.transparent,
                            hoverColor: theme.colors.fill,
                            pressedColor: theme.colors.fillHover,
                            onTap: () async {
                              await route.push(context);
                              if (context.mounted) {
                                ref.invalidate(storageReportProvider);
                              }
                            },
                            child: cell,
                          );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
