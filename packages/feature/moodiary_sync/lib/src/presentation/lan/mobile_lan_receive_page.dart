import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

import 'lan_receive_controller.dart';
import 'lan_receive_status.dart';

class MobileLanReceivePage extends ConsumerStatefulWidget {
  const MobileLanReceivePage({super.key});

  @override
  ConsumerState<MobileLanReceivePage> createState() =>
      _MobileLanReceivePageState();
}

class _MobileLanReceivePageState extends ConsumerState<MobileLanReceivePage> {
  late final LanReceiveController controller;

  @override
  void initState() {
    super.initState();
    final register = context
        .getInheritedWidgetOfExactType<TransferScope>()
        ?.register;
    controller =
        LanReceiveController(
            ref.read(lanReceiverFactoryProvider),
            (progress) => register?.call(.receive, progress: progress),
          )
          ..addListener(_refresh)
          ..start();
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _copy(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    toast.success(message: tip);
  }

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.sync.lanReceiveTitle)),
      body: controller.startError != null
          ? Center(
              child: Padding(
                padding: const .all(24),
                child: Text(
                  controller.startError!,
                  style: context.theme.typography.bodyMedium.dangerText,
                ),
              ),
            )
          : !controller.ready
          ? const MSpinner.page()
          : ListView(
              padding: const .fromLTRB(20, 8, 20, 32),
              children: [
                Center(child: _StatusHero(state: controller.state)),
                const SizedBox(height: 4),
                Center(child: LanReceiveStatus(state: controller.state)),
                const SizedBox(height: 28),
                Center(
                  child: Text(
                    context.l10n.sync.lanPin,
                    style: context.theme.typography.labelLarge.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                LanPinBoxes(
                  pin: controller.pin,
                  onTap: () =>
                      _copy(controller.pin, context.l10n.sync.lanPinCopied),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    context.l10n.sync.lanPinHelp,
                    style: context.theme.typography.bodySmall.textMuted,
                  ),
                ),
                const SizedBox(height: 28),
                _AddressCard(
                  ips: controller.addresses,

                  onCopy: (address) =>
                      _copy(address, context.l10n.sync.lanAddressCopied),
                ),
              ],
            ),
    );
  }
}

class _StatusHero extends StatelessWidget {
  final LanReceiveState state;

  const _StatusHero({required this.state});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final (icon, active) = switch (state) {
      LanReceiveWaiting() => (LucideIcons.radioTower, true),
      LanReceiveReceiving() => (LucideIcons.download, true),
      LanReceiveImporting() => (LucideIcons.refreshCw, true),
      LanReceiveDone() => (LucideIcons.check, false),
      LanReceiveFailed() => (LucideIcons.x, false),
    };
    return LanRipple(
      size: 168,
      active: active,
      backgroundColor: state is LanReceiveFailed
          ? scheme.danger.subtle
          : scheme.accentSoft,
      child: Icon(
        icon,
        size: 34,
        color: state is LanReceiveFailed
            ? scheme.danger.onSubtle
            : scheme.onAccentSoft,
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  final List<String> ips;

  final void Function(String address) onCopy;

  const _AddressCard({required this.ips, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    return MSurface(
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Text(
            context.l10n.sync.lanLocalAddress,
            style: typography.labelLarge.textMuted,
          ),
          const SizedBox(height: 10),
          if (ips.isEmpty)
            Text(
              context.l10n.sync.lanNoWifi,
              style: typography.bodyMedium.dangerText,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ip in ips) _AddressChip(address: ip, onCopy: onCopy),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            context.l10n.sync.lanReceiveHint,
            style: typography.bodySmall.textMuted,
          ),
        ],
      ),
    );
  }
}

class _AddressChip extends StatelessWidget {
  final String address;
  final void Function(String address) onCopy;

  const _AddressChip({required this.address, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final outer = MuiRadius.of(context);
    final controlRadius = MuiRadius.forHeight(theme.density.controlSm);
    final chipRadius = outer == null
        ? controlRadius
        : math.min(controlRadius, MuiRadius.insideValue(outer.topLeft.x, 4));
    return MSurface(
      radius: chipRadius,
      onTap: () => onCopy(address),
      child: Padding(
        padding: const .symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: .min,
          children: [
            Text(address, style: theme.typography.bodyMedium.mono.text.tabular),
            const SizedBox(width: 6),
            Icon(LucideIcons.copy, size: 14, color: scheme.textMuted),
          ],
        ),
      ),
    );
  }
}
