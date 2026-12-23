import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_sync/src/data/lan/lan_discovery.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/lan/lan_widgets.dart';

import 'lan_send_controller.dart';
import 'lan_send_status.dart';

class MobileLanSendPage extends ConsumerStatefulWidget {
  const MobileLanSendPage({super.key});

  @override
  ConsumerState<MobileLanSendPage> createState() => _MobileLanSendPageState();
}

class _MobileLanSendPageState extends ConsumerState<MobileLanSendPage> {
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

  Widget _sectionLabel(BuildContext context, String text) => Padding(
    padding: const .only(bottom: 10),
    child: Text(text, style: context.theme.typography.labelLarge.textMuted),
  );

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.sync.lanSendTitle)),
      body: ListView(
        padding: const .fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            context.l10n.sync.lanSendIntro,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          const SizedBox(height: 20),
          _sectionLabel(context, context.l10n.sync.lanNearbyDevices),
          _PeerList(
            peers: controller.peers,
            selectedAddress: _hostController.text.trim(),
            enabled: !controller.running,
            addressOf: controller.peerAddress,
            onPick: _pickPeer,
          ),
          const SizedBox(height: 20),
          _sectionLabel(context, context.l10n.sync.lanReceiverAddress),
          MField(
            controller: _hostController,
            enabled: !controller.running,
            keyboardType: .url,
            hintText: context.l10n.sync.lanAddressHint,
            leading: const Icon(LucideIcons.network),
            showClear: false,
          ),
          const SizedBox(height: 20),
          _sectionLabel(context, context.l10n.sync.lanPin),
          LanPinInput(controller: _pinController, enabled: !controller.running),
          const SizedBox(height: 6),
          Center(
            child: Text(
              context.l10n.sync.lanPinHint,
              style: context.theme.typography.bodySmall.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: MButton(
              label: context.l10n.sync.lanSendAction,
              onPressed:
                  controller.canSend(_hostController.text, _pinController.text)
                  ? _send
                  : null,
              icon: const Icon(LucideIcons.send),
            ),
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: controller.running
                ? LanProgressCard(progress: controller.progress)
                : controller.result != null
                ? LanResultCard.success(controller.result!)
                : controller.error != null
                ? LanResultCard.error(controller.error!)
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _PeerList extends StatelessWidget {
  final List<LanPeer> peers;
  final String selectedAddress;
  final bool enabled;
  final String Function(LanPeer) addressOf;
  final void Function(LanPeer) onPick;

  const _PeerList({
    required this.peers,
    required this.selectedAddress,
    required this.enabled,
    required this.addressOf,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    if (peers.isEmpty) {
      return MSurface(
        padding: const .symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const MSpinner(size: MSpinner.sm),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.sync.lanSearching,
                style: context.theme.typography.bodySmall.textMuted,
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final (index, peer) in peers.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          _PeerTile(
            peer: peer,
            address: addressOf(peer),
            selected: addressOf(peer) == selectedAddress,
            enabled: enabled,
            onPick: onPick,
          ),
        ],
      ],
    );
  }
}

class _PeerTile extends StatelessWidget {
  final LanPeer peer;
  final String address;
  final bool selected;
  final bool enabled;
  final void Function(LanPeer) onPick;

  const _PeerTile({
    required this.peer,
    required this.address,
    required this.selected,
    required this.enabled,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final typography = theme.typography;
    final radius = theme.containerBorderRadius(.group);
    return MuiRadiusScope(
      radius: radius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: MuiShape.decoration(
          color: selected ? scheme.selected : scheme.fillSubtle,
          borderRadius: radius,
        ),
        child: MInkWell(
          borderRadius: radius,
          onTap: enabled && peer.compatible ? () => onPick(peer) : null,
          child: Padding(
            padding: const .all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: .circle,
                    color: selected ? scheme.accent : scheme.fill,
                  ),
                  child: Icon(
                    LucideIcons.smartphone,
                    size: 20,
                    color: selected ? scheme.onAccent : scheme.textMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Text(
                        peer.name,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: selected
                            ? typography.titleSmall.onSelected
                            : typography.titleSmall.text,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        address,
                        style: selected
                            ? typography.bodySmall.mono.onSelected
                            : typography.bodySmall.mono.textMuted,
                      ),
                      if (!peer.compatible) ...[
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.sync.lanPeerIncompatible(
                            version: lanDisplayVersion(peer.version),
                          ),
                          style: typography.bodySmall.dangerText,
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected)
                  Icon(LucideIcons.circleCheck, color: scheme.onSelected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
