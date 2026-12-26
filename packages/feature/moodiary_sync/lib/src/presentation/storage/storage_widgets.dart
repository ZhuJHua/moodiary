import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../../data/sync_data_providers.dart';
import 'storage_controller.dart';
import 'storage_size.dart';

const storageAreas = <List<StorageArea>>[
  [.image, .audio, .video],
  [.cache],
  [.database],
  [.model, .other, .logs, .legacyBackups],
  [.font],
  [.file],
];
const desktopStorageAreas = <List<StorageArea>>[
  [.image, .audio, .video],
  [.cache],
  [.database],
  [.other, .logs, .legacyBackups],
  [.font],
  [.file],
  [.model],
];
String storageAreaName(BuildContext context, int index) => switch (index) {
  0 => context.l10n.storage.media,
  1 => context.l10n.storage.cache,
  2 => context.l10n.storage.database,
  3 => context.l10n.storage.other,
  4 => context.l10n.storage.font,
  5 => context.l10n.storage.file,
  _ => context.l10n.storage.model,
};

String _storageItemName(BuildContext context, Reclaimable item) =>
    switch (item.kind) {
      .cache => context.l10n.storage.cache,
      .unusedMedia => context.l10n.storage.unusedMedia,
      .legacyBackup => context.l10n.storage.legacy,
    };

class StorageViewState {
  final StorageDisplay display;
  final List<Reclaimable> items;
  final StorageSelectionState selection;

  const StorageViewState(this.display, this.items, this.selection);

  factory StorageViewState.watch(WidgetRef ref) {
    final display = ref.watch(storageDisplayControllerProvider);
    return StorageViewState(
      display,
      storageReclaimables(
        display.report,
        syncBusy: ref.watch(syncOperationBusyProvider),
        canClean: display.canClean,
      ),
      ref.watch(storageSelectionProvider),
    );
  }
  String actionLabel(BuildContext context) => hasError
      ? context.l10n.storage.failed
      : scanning
      ? context.l10n.storage.counting
      : selected.isNotEmpty
      ? context.l10n.storage.clean(size: storageSize(selectedBytes))
      : items.isEmpty
      ? context.l10n.storage.allClean
      : context.l10n.storage.nothingSelected;
  StorageReport? get progress => display.report;
  Set<StorageCleanupKind> get checked => selection.checked;
  bool get cleaning => selection.cleaning;
  bool get hasError => display.error != null;

  bool get scanning => display.scanning;
  List<Reclaimable> get selected => selection.selected(items);
  int get selectedBytes => selected.fold(0, (sum, i) => sum + i.bytes);
  int get reclaimableBytes => items
      .where((i) => !i.status.isLoading && !i.status.hasError)
      .fold(0, (sum, i) => sum + i.bytes);
  bool get needsConfirmation => selected.any((i) => i.safety == .careful);
}

Future<void> cleanStorage(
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
          for (final item in confirmedItems)
            _SheetLine(
              name: _storageItemName(context, item),
              bytes: item.bytes,
            ),
          const MListDivider(indent: 0, endIndent: 0),
          _SheetLine(
            name: context.l10n.storage.total,
            bytes: state.selectedBytes,
          ),
          const SizedBox(height: 16),
          MNoticeItem(
            icon: LucideIcons.triangleAlert,
            title: context.l10n.storage.warning(
              names: confirmedItems
                  .where((i) => i.safety == .careful)
                  .map((i) => _storageItemName(context, i))
                  .join(context.l10n.storage.listSeparator),
            ),
          ),
        ],
      ),
    );
    if (!confirmed || !context.mounted) return;
  }
  try {
    late final int freed;
    final ran = await WriteScope.run(context, () async {
      freed = await ref
          .read(storageSelectionProvider.notifier)
          .clean(confirmedItems);
    });
    if (!ran) return;
    toast.success(message: l10n.storage.freed(size: storageSize(freed)));
  } catch (_) {
    toast.error(message: l10n.storage.cleanFailed);
  }
}

class StorageReclaimTile extends ConsumerWidget {
  final Reclaimable item;
  final StorageViewState state;
  const StorageReclaimTile({
    super.key,
    required this.item,
    required this.state,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = item.available && !state.cleaning;
    final parts = [
      storageSize(item.bytes),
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
      title: _storageItemName(context, item),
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
          style: context.theme.typography.bodyMedium.text.tabular,
        ),
      ],
    ),
  );
}

class StorageSwatch extends StatelessWidget {
  final Color color;
  const StorageSwatch({super.key, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(MuiRadius.forHeight(10)),
    ),
  );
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
