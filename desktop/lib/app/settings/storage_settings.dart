import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'settings_page.dart';

class DesktopStorageSettingsPage extends ConsumerWidget {
  const DesktopStorageSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = StorageViewState.watch(ref);
    final display = state.display;
    final items = state.items;
    final selected = state.selected;
    final label = state.hasError
        ? context.l10n.storage.failed
        : state.scanning
        ? context.l10n.storage.counting
        : selected.isNotEmpty
        ? context.l10n.storage.clean(size: storageSize(state.selectedBytes))
        : items.isEmpty
        ? context.l10n.storage.allClean
        : context.l10n.storage.nothingSelected;

    final t = context.l10n.desktop;
    final storage = context.l10n.storage;
    final theme = context.theme;
    return DesktopSettingsPage(
      title: storage.title,
      action: MButton(
        label: theme.platform == TargetPlatform.macOS
            ? t.showFinder
            : t.showExplorer,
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
        SliverToBoxAdapter(child: _Overview(state: state)),
        if (state.hasError)
          SliverToBoxAdapter(
            child: MCallout(
              level: .error,
              message: storage.failed,
              actionLabel: storage.retry,
              onAction: () => ref.invalidate(storageReportProvider),
            ),
          ),
        for (final safety in ReclaimSafety.values)
          if (state.scanning || items.any((item) => item.safety == safety))
            SliverOpacity(
              opacity: state.scanning ? theme.states.disabledOpacity : 1,
              sliver: MSliverSettingGroup(
                title: safety == .safe ? storage.recommended : storage.careful,
                children: [
                  if (state.scanning)
                    for (final name
                        in safety == .safe
                            ? [storage.cache, storage.partial]
                            : [storage.unusedMedia])
                      MListTile(
                        title: name,
                        subtitle: safety == .safe
                            ? '${storage.counting}…'
                            : t.checkMedia,
                        trailing: const MSelectMark(selected: false),
                      )
                  else
                    for (final item in items.where(
                      (item) => item.safety == safety,
                    ))
                      _ReclaimTile(item: item, state: state),
                ],
              ),
            ),
      ],
      footer: SizedBox(
        height: 56,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  state.scanning
                      ? t.scanPending
                      : selected.isEmpty
                      ? label
                      : t.selectedStorage(
                          count: selected.length,
                          size: storageSize(state.selectedBytes),
                        ),
                  style: theme.typography.bodySmall.textMuted,
                ),
              ),
              MButton(
                busy: state.cleaning,
                label: selected.isEmpty && !state.scanning
                    ? storage.confirm
                    : label,
                onPressed:
                    !display.canClean || selected.isEmpty || state.cleaning
                    ? null
                    : () => _clean(context, ref, state),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _clean(
    BuildContext context,
    WidgetRef ref,
    StorageViewState state,
  ) async {
    final confirmedItems = List<Reclaimable>.unmodifiable(state.selected);
    if (state.needsConfirmation) {
      final confirmed = await MAlert.confirm(
        context,
        title: context.l10n.storage.confirmTitle(count: confirmedItems.length),
        icon: LucideIcons.trash2,
        isDestructive: true,
        confirmLabel: context.l10n.storage.confirm,
        cancelLabel: context.l10n.storage.cancel,
        content: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            MSurface(
              level: .low,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: .min,
                children: [
                  for (final item in confirmedItems)
                    _SheetLine(
                      name: storageItemName(context, item),
                      bytes: item.bytes,
                    ),
                  const MListDivider(),
                  _SheetLine(
                    name: context.l10n.desktop.estimated,
                    bytes: state.selectedBytes,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.desktop.storageWarning(
                names: confirmedItems
                    .where((item) => item.safety == .careful)
                    .map((item) {
                      final counts = _counts(context, item);
                      return [
                        storageItemName(context, item),
                        if (counts.isNotEmpty)
                          '(${counts.join(context.l10n.storage.listSeparator)})',
                      ].join(' ');
                    })
                    .join(context.l10n.storage.listSeparator),
              ),
              style: context.theme.typography.bodySmall.textMuted,
            ),
          ],
        ),
      );
      if (!confirmed || !context.mounted) return;
    }
    try {
      final freed = await ref
          .read(storageSelectionProvider.notifier)
          .clean(confirmedItems);
      toast.success(message: l10n.storage.freed(size: storageSize(freed)));
    } catch (_) {
      toast.error(message: l10n.storage.cleanFailed);
    }
  }
}

class _Overview extends ConsumerWidget {
  final StorageViewState state;
  const _Overview({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final progress = state.progress;
    final values = [
      for (final areas in storageAreas)
        areas.fold(0, (sum, a) => sum + (progress?.bytes[a] ?? 0)).toDouble(),
    ];
    final current = progress == null
        ? 0
        : storageAreas.indexWhere((areas) => areas.contains(progress.area));

    final t = context.l10n.storage;
    final colors = StoragePalette.of(context);
    final type = theme.typography;
    final muted = type.bodySmall.textMuted;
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
              Text(t.used, style: muted),
              Text(
                '${storageSize(progress?.total ?? 0)}${state.scanning ? '…' : ''}',
                style: type.headlineSmall.emphasized.text.tabular,
              ),
              const Spacer(),
              Text(t.reclaimable, style: muted),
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
                    t.scanning(
                      area: storageAreaName(context, current < 0 ? 4 : current),
                    ),
                    style: muted,
                  ),
                ),
                Text(
                  context.l10n.desktop.scanFiles(count: progress?.files ?? 0),
                  style: muted,
                ),
              ],
            ),
          GridView.count(
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 4,
            mainAxisExtent: 18,
            mainAxisSpacing: 6,
            crossAxisSpacing: 12,
            children: [
              for (final i in [0, 1, 2, 3, 5, 4, 6])
                Builder(
                  builder: (context) {
                    final done =
                        progress != null &&
                        storageAreas[i].every(progress.done.contains);
                    final value = values[i];
                    final route = switch (i) {
                      0 => const ServicesRoute(),
                      5 => const FontRoute(),
                      _ => null,
                    };
                    final cell = Row(
                      spacing: 5,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colors[i],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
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
                      ],
                    );
                    return route == null
                        ? cell
                        : MInkWell(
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
              Align(
                alignment: .centerRight,
                child: Text(
                  state.scanning
                      ? '${t.counting}…'
                      : state.hasError
                      ? t.failed
                      : t.complete,
                  style: muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

List<String> _counts(BuildContext context, Reclaimable item) => [
  for (final entry in item.counts.entries)
    switch (entry.key) {
      .image => context.l10n.media.imageCount(count: entry.value),
      .audio => context.l10n.media.audioCount(count: entry.value),
      .video => context.l10n.media.videoCount(count: entry.value),
      .file => context.l10n.media.fileCount(count: entry.value),
    },
];

class _ReclaimTile extends ConsumerWidget {
  final Reclaimable item;
  final StorageViewState state;
  const _ReclaimTile({required this.item, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = item.available && !state.cleaning;
    final parts = [
      storageSize(item.bytes),
      if (item.kind == .retiredModel) context.l10n.storage.noLongerUsed,
      ..._counts(context, item),
      if (item.kind == .unusedMedia) context.l10n.storage.irreversible,
    ];
    final subtitle = item.busy
        ? context.l10n.storage.syncing
        : item.status.hasError
        ? context.l10n.storage.failed
        : item.status.isLoading
        ? context.l10n.storage.counting
        : parts.join(' · ');
    return MListTile.checkbox(
      title: storageItemName(context, item),
      subtitle: subtitle,
      value: state.checked.contains(item.kind),
      onChanged: enabled
          ? (_) => ref.read(storageSelectionProvider.notifier).toggle(item.kind)
          : null,
    );
  }
}

class _SheetLine extends StatelessWidget {
  final String name;
  final int bytes;
  const _SheetLine({required this.name, required this.bytes});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(name)),
        const SizedBox(width: 12),
        Text(
          storageSize(bytes),
          style: context.theme.typography.bodyMedium.text.copyWith(
            fontFeatures: const [.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}
