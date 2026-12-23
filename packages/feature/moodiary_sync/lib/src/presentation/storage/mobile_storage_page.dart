import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

import 'storage_bar.dart';
import 'storage_controller.dart';
import 'storage_palette.dart';
import 'storage_size.dart';
import 'storage_widgets.dart';

class MobileStoragePage extends ConsumerWidget {
  const MobileStoragePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = StorageViewState.watch(ref);
    final items = state.items;
    final selected = state.selected;
    final label = state.actionLabel(context);
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.storage.title)),
      body: Padding(
        padding: const .symmetric(horizontal: 8),
        child: CustomScrollView(
          slivers: [
            const SliverGap(16),
            _Categories(state: state),
            if (state.hasError)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const .all(16),
                  child: Row(
                    children: [
                      Expanded(child: Text(context.l10n.storage.failed)),
                      MButton(
                        variant: .plain,
                        label: context.l10n.storage.retry,
                        onPressed: () => ref.invalidate(storageReportProvider),
                      ),
                    ],
                  ),
                ),
              ),
            for (final safety in ReclaimSafety.values)
              if (items.any((i) => i.safety == safety))
                MSliverSettingGroup(
                  title: safety == .safe
                      ? context.l10n.storage.recommended
                      : context.l10n.storage.careful,
                  children: [
                    for (final item in items.where((i) => i.safety == safety))
                      StorageReclaimTile(item: item, state: state),
                  ],
                ),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
      bottomBar: SafeArea(
        top: false,
        child: Padding(
          padding: const .fromLTRB(16, 12, 16, 12),
          child: MButton(
            busy: state.cleaning,
            label: label,
            onPressed: selected.isEmpty
                ? null
                : () => cleanStorage(context, ref, state),
          ),
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  final StorageViewState state;
  const _Overview({required this.state});
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final progress = state.progress;
    final values = [
      for (final areas in storageAreas)
        areas.fold(0, (sum, a) => sum + (progress?.bytes[a] ?? 0)).toDouble(),
    ];
    final current = progress == null
        ? 0
        : storageAreas.indexWhere((areas) => areas.contains(progress.area));
    return Padding(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            crossAxisAlignment: .end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(
                      context.l10n.storage.used,
                      style: theme.typography.bodySmall.textMuted,
                    ),
                    _AnimatedSize(
                      bytes: progress?.total ?? 0,
                      style: theme.typography.headlineMedium.emphasized.text,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: .end,
                children: [
                  Text(
                    context.l10n.storage.reclaimable,
                    style: theme.typography.bodySmall.textMuted,
                  ),
                  _AnimatedSize(
                    bytes: state.reclaimableBytes,
                    style: theme.typography.titleMedium.emphasized.text,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          StorageBar(
            values: values,
            colors: StoragePalette.of(context),
            scanning: state.scanning,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (state.scanning) const _PulseDot(),
              Expanded(
                child: Text(
                  state.scanning
                      ? context.l10n.storage.scanning(
                          area: storageAreaName(
                            context,
                            current < 0 ? 4 : current,
                          ),
                        )
                      : state.hasError
                      ? context.l10n.storage.failed
                      : context.l10n.storage.complete,
                  style: theme.typography.labelSmall.textMuted,
                ),
              ),
              if (state.scanning)
                Text(
                  context.l10n.storage.fileCount(count: progress?.files ?? 0),
                  style: theme.typography.labelSmall.textMuted.tabular,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  final StorageViewState state;
  const _Categories({required this.state});

  @override
  Widget build(BuildContext context) {
    final progress = state.progress;
    return MSliverSettingGroup(
      children: [
        _Overview(state: state),
        for (var i = 0; i < storageAreas.length; i++)
          _Category(
            index: i,
            bytes: storageAreas[i].fold(
              0,
              (sum, a) => sum + (progress?.bytes[a] ?? 0),
            ),
            done:
                progress != null &&
                storageAreas[i].every(progress.done.contains),
            reclaimable: state.items
                .where(
                  (item) => !item.status.isLoading && !item.status.hasError,
                )
                .fold(0, (sum, item) => sum + item.bytesIn(storageAreas[i])),
          ),
      ],
    );
  }
}

class _Category extends ConsumerWidget {
  final int index;
  final int bytes;
  final int reclaimable;
  final bool done;
  const _Category({
    required this.index,
    required this.bytes,
    required this.done,
    required this.reclaimable,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = switch (index) {
      0 => const ServicesRoute(),
      1 => const MediaRoute(),
      5 => const FontRoute(),
      6 => const MediaRoute(type: 'file'),
      _ => null,
    };
    final size = Column(
      mainAxisSize: .min,
      crossAxisAlignment: .end,
      children: [
        _AnimatedSize(
          bytes: bytes,
          suffix: done ? '' : '…',
          style: context.theme.typography.bodySmall.textMuted,
        ),
        if (reclaimable > 0)
          Text(
            context.l10n.storage.cleanable(size: storageSize(reclaimable)),
            style: context.theme.typography.labelSmall.textMuted.tabular,
          ),
      ],
    );
    return MListTile(
      onTap: route == null
          ? null
          : () async {
              await route.push(context);
              if (!context.mounted) return;
              ref.invalidate(storageReportProvider);
            },
      leading: Container(
        width: 10,
        height: 10,
        decoration: MuiShape.decoration(
          color: StoragePalette.of(context)[index],
          borderRadius: .circular(context.theme.radii.sm),
        ),
      ),
      title: storageAreaName(context, index),
      trailing: route == null
          ? size
          : Row(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                size,
                Icon(
                  LucideIcons.chevronRight,
                  color: context.theme.colors.textMuted,
                ),
              ],
            ),
    );
  }
}

class _AnimatedSize extends StatelessWidget {
  final int bytes;
  final TextStyle style;
  final String suffix;
  const _AnimatedSize({
    required this.bytes,
    required this.style,
    this.suffix = '',
  });
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: bytes.toDouble()),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
    builder: (context, value, _) =>
        Text('${storageSize(value)}$suffix', style: style.tabular),
  );
}

class _PulseDot extends StatefulWidget {
  const _PulseDot();
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
    lowerBound: 0.25,
    upperBound: 1,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(right: 6),
    child: FadeTransition(
      opacity: _controller,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          shape: .circle,
          color: context.theme.colors.textMuted,
        ),
      ),
    ),
  );
}
