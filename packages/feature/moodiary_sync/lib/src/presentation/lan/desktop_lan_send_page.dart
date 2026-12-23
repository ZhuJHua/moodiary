import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_discovery.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';

import 'lan_send_controller.dart';
import 'lan_send_status.dart';
import 'lan_widgets.dart';

class DesktopLanSendPage extends ConsumerStatefulWidget {
  const DesktopLanSendPage({super.key});

  @override
  ConsumerState<DesktopLanSendPage> createState() => _DesktopLanSendPageState();
}

class _DesktopLanSendPageState extends ConsumerState<DesktopLanSendPage> {
  final controller = LanSendController();
  late final TextEditingController _hostController = TextEditingController(
    text: controller.savedTarget,
  );
  final TextEditingController _pinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    controller
      ..addListener(_refresh)
      ..start();
    _hostController.addListener(_refresh);
    _pinController.addListener(_refresh);
  }

  @override
  void dispose() {
    controller.dispose();
    _hostController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _pickPeer(LanPeer peer) {
    _hostController.text = controller.peerAddress(peer);
  }

  Future<void> _send() async {
    final message = await controller.send(
      _hostController.text,
      _pinController.text,
      archive: () => ref.read(localArchiveProvider),
      http: () => ref.read(httpClientProvider),
      register: () => TransferScope.begin(
        context,
        .send,
        progress: controller.progressLabel,
      ),
    );
    if (message != null) toast.info(message: message);
  }

  @override
  Widget build(BuildContext context) {
    return DesktopSettingsPage(
      parents: [context.l10n.app.settingsSyncAndBackup],
      title: context.l10n.sync.lanSendTitle,
      footer: DesktopSettingsFooter(
        summary: Text(
          context.l10n.sync.lanTransferEncrypted,
          style: context.theme.typography.bodySmall.textMuted,
        ),
        actions: [
          MButton(
            label: context.l10n.sync.lanSendAction,
            onPressed:
                controller.canSend(_hostController.text, _pinController.text)
                ? _send
                : null,
          ),
        ],
      ),
      slivers: [
        MSliverSettingGroup(
          title: context.l10n.sync.lanNearbyDevices,
          first: true,
          showLeadingIcons: true,
          dividerIndent: MListTile.leadingTextInsetOf(context),
          children: [
            if (controller.peers.isEmpty)
              MListTile(
                title: context.l10n.sync.lanSearching,
                trailing: const MSpinner(),
              )
            else
              for (final peer in controller.peers)
                MListTile(
                  leading: const Icon(LucideIcons.monitor, size: 16),
                  title: peer.name,
                  subtitle: peer.compatible
                      ? controller.peerAddress(peer)
                      : context.l10n.sync.lanPeerIncompatible(
                          version: lanDisplayVersion(peer.version),
                        ),
                  trailing:
                      controller.peerAddress(peer) ==
                          _hostController.text.trim()
                      ? Icon(
                          LucideIcons.check,
                          color: context.theme.colors.accentText,
                        )
                      : null,
                  onTap: !controller.running && peer.compatible
                      ? () => _pickPeer(peer)
                      : null,
                ),
          ],
        ),
        SliverToBoxAdapter(
          child: MListGroup(
            children: [
              MListHeader(title: context.l10n.sync.lanPairSection),
              Padding(
                padding: const .fromLTRB(8, 12, 8, 0),
                child: Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    MField(
                      label: context.l10n.sync.lanReceiverAddress,
                      controller: _hostController,
                      enabled: !controller.running,
                      keyboardType: .url,
                      hintText: context.l10n.sync.lanAddressHint,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          context.l10n.sync.lanPin,
                          style: context.theme.typography.bodySmall.textMuted,
                        ),
                        Expanded(
                          child: Text(
                            context.l10n.sync.lanPinHint,
                            style: context.theme.typography.bodySmall.textMuted,
                            textAlign: .end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: .centerLeft,
                      child: LanPinInput(
                        controller: _pinController,
                        enabled: !controller.running,
                      ),
                    ),
                    if (controller.running)
                      LanProgressCard(progress: controller.progress)
                    else if (controller.result != null)
                      LanResultCard.success(controller.result!)
                    else if (controller.error != null)
                      LanResultCard.error(controller.error!),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
