import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_receiver.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

import 'lan_receive_controller.dart';
import 'lan_receive_status.dart';

class DesktopLanReceivePage extends ConsumerStatefulWidget {
  const DesktopLanReceivePage({super.key});

  @override
  ConsumerState<DesktopLanReceivePage> createState() =>
      _DesktopLanReceivePageState();
}

class _DesktopLanReceivePageState extends ConsumerState<DesktopLanReceivePage> {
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
    final type = context.theme.typography;
    void copyPin() => _copy(controller.pin, context.l10n.sync.lanPinCopied);
    return DesktopSettingsPage(
      parents: [context.l10n.app.settingsSyncAndBackup],
      title: context.l10n.sync.lanReceiveTitle,
      slivers: [
        SliverToBoxAdapter(
          child: controller.startError != null
              ? MCallout(level: .error, message: controller.startError!)
              : !controller.ready
              ? const Center(child: MSpinner())
              : MListGroup(
                  children: [
                    MListHeader(
                      title: context.l10n.sync.lanPin,
                      first: true,
                      trailing: controller.state is LanReceiveWaiting
                          ? Row(
                              mainAxisSize: .min,
                              spacing: 6,
                              children: [
                                Icon(
                                  LucideIcons.wifi,
                                  size: 16,
                                  color: context.theme.colors.textMuted,
                                ),
                                Text(
                                  context.l10n.sync.lanWaiting,
                                  style: type.bodySmall.textMuted,
                                ),
                              ],
                            )
                          : null,
                    ),
                    Padding(
                      padding: const .fromLTRB(8, 6, 8, 0),
                      child: Column(
                        crossAxisAlignment: .start,
                        spacing: 12,
                        children: [
                          if (controller.state is! LanReceiveWaiting)
                            LanReceiveStatus(state: controller.state),
                          Row(
                            spacing: 12,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: .scaleDown,
                                  child: LanPinBoxes(pin: controller.pin),
                                ),
                              ),
                              MIconButton(
                                tooltip: context.l10n.sync.lanCopyPin,
                                icon: const Icon(LucideIcons.copy, size: 16),
                                onPressed: copyPin,
                              ),
                            ],
                          ),
                          Text(
                            context.l10n.sync.lanPairHint,
                            style: type.bodySmall.textMuted,
                          ),
                        ],
                      ),
                    ),
                    MListHeader(title: context.l10n.sync.lanInfoSection),
                    Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        if (controller.addresses.isEmpty)
                          Padding(
                            padding: const .symmetric(horizontal: 8),
                            child: Text(
                              context.l10n.sync.lanNoWifi,
                              style: context
                                  .theme
                                  .typography
                                  .bodyMedium
                                  .dangerText,
                            ),
                          )
                        else
                          MListGroup(
                            children: [
                              for (final (i, ip)
                                  in controller.addresses.indexed)
                                Builder(
                                  builder: (context) {
                                    final address = ip;
                                    final title =
                                        controller.addresses.length > 1
                                        ? '${context.l10n.sync.lanLocalAddress} ${i + 1}'
                                        : context.l10n.sync.lanLocalAddress;
                                    return MListTile(
                                      title: title,
                                      secondaryTrailing: Text(
                                        address,
                                        style: type.bodyMedium.mono.textMuted,
                                      ),
                                      trailing: MIconButton(
                                        tooltip:
                                            context.l10n.sync.lanCopyAddress,
                                        icon: const Icon(
                                          LucideIcons.copy,
                                          size: 16,
                                        ),
                                        onPressed: () => _copy(
                                          address,
                                          context.l10n.sync.lanAddressCopied,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const .symmetric(horizontal: 8),
                          child: Text(
                            context.l10n.sync.lanReceiveHint,
                            style: context.theme.typography.bodySmall.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
