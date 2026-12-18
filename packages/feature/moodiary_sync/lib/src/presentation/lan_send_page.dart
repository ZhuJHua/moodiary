import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/src/data/lan/lan_discovery.dart';
import 'package:moodiary_sync/src/data/lan/lan_protocol.dart';
import 'package:moodiary_sync/src/data/lan/lan_sender.dart';
import 'package:moodiary_sync/src/data/sync.dart';
import 'package:moodiary_sync/src/data/sync_data_providers.dart';
import 'package:moodiary_sync/src/presentation/widget/lan_widgets.dart';

import '../data/sync_cancellation_token.dart';

part 'desktop_lan_send_page.dart';

class LanSendPage extends ConsumerStatefulWidget {
  const LanSendPage({super.key});

  @override
  ConsumerState<LanSendPage> createState() => _LanSendPageState();
}

class _LanSendPageState extends ConsumerState<LanSendPage> {
  late final TextEditingController _hostController = TextEditingController(
    text: MoodiaryKVs.lanSendTarget.get(),
  );
  final TextEditingController _pinController = TextEditingController();
  List<LanPeer> _peers = const [];
  late final _browser = LanBrowser((peers) {
    if (mounted) setState(() => _peers = peers);
  });

  bool _running = false;
  LanSendProgress? _progress;
  String? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _browser.start();
    _hostController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _browser.stop();
    _hostController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  String _peerAddress(LanPeer peer) =>
      peer.port == lanDefaultPort ? peer.host : '${peer.host}:${peer.port}';

  void _pickPeer(LanPeer peer) {
    _hostController.text = _peerAddress(peer);
  }

  Future<void> _send() async {
    final target = _hostController.text.trim();
    final pin = _pinController.text.trim();
    if (target.isEmpty) {
      toast.info(message: l10n.sync.lanPickDevice);
      return;
    }
    if (pin.length != 6) {
      toast.info(message: l10n.sync.lanNeedPin);
      return;
    }
    final String host;
    int port = lanDefaultPort;
    final colonIdx = target.lastIndexOf(':');
    if (colonIdx > 0 && !target.contains('::')) {
      host = target.substring(0, colonIdx);
      final parsed = int.tryParse(target.substring(colonIdx + 1));
      if (parsed == null || parsed <= 0 || parsed > 65535) {
        toast.info(message: l10n.sync.lanBadAddress);
        return;
      }
      port = parsed;
    } else {
      host = target;
    }
    MoodiaryKVs.lanSendTarget.set(target);

    setState(() {
      _running = true;
      _progress = null;
      _result = null;
      _error = null;
    });
    final finish = TransferScope.begin(
      context,
      .send,
      progress: () {
        final p = _progress;
        if (p == null) return null;
        return p.total == null
            ? lanFmtBytes(p.sent)
            : '${lanFmtBytes(p.sent)} / ${lanFmtBytes(p.total!)}';
      },
    );
    try {
      final archive = ref.read(localArchiveProvider);
      final result =
          await LanSender(
            http: ref.read(httpClientProvider),
            archiveBuilder: (remote, password) => archive.exportDelta(
              remote: remote,
              zipPassword: password,
              cancellation: SyncCancellationToken(),
            ),
          ).send(
            host: host,
            port: port,
            pin: pin,
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
          );
      if (!mounted) return;
      setState(() => _result = result.describe());
    } on SyncException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      finish?.call();
      if (mounted) setState(() => _running = false);
    }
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
            peers: _peers,
            selectedAddress: _hostController.text.trim(),
            enabled: !_running,
            addressOf: _peerAddress,
            onPick: _pickPeer,
          ),
          const SizedBox(height: 20),
          _sectionLabel(context, context.l10n.sync.lanReceiverAddress),
          MField(
            controller: _hostController,
            enabled: !_running,
            keyboardType: .url,
            hintText: context.l10n.sync.lanAddressHint,
            leading: const Icon(LucideIcons.network),
            showClear: false,
          ),
          const SizedBox(height: 20),
          _sectionLabel(context, context.l10n.sync.lanPin),
          LanPinInput(controller: _pinController, enabled: !_running),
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
              onPressed: _running ? null : _send,
              icon: const Icon(LucideIcons.send),
            ),
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _running
                ? _ProgressCard(progress: _progress)
                : _result != null
                ? _ResultCard.success(_result!)
                : _error != null
                ? _ResultCard.error(_error!)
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
                        style:
                            (selected
                                    ? typography.bodySmall.onSelected
                                    : typography.bodySmall.textMuted)
                                .copyWith(fontFamily: 'monospace'),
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

class _ProgressCard extends StatelessWidget {
  final LanSendProgress? progress;

  const _ProgressCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    final phase = progress?.phase ?? .connecting;
    final label = switch (phase) {
      .connecting => context.l10n.sync.lanConnecting,
      .packing => context.l10n.sync.lanPacking,
      .uploading => context.l10n.sync.lanUploading,
      .applying => context.l10n.sync.lanApplying,
    };
    final sent = progress?.sent ?? 0;
    final total = progress?.total;
    return MSurface(
      key: const ValueKey('progress'),
      padding: const .all(16),
      child: Column(
        crossAxisAlignment: .start,
        children: [
          Row(
            children: [
              const MSpinner(size: MSpinner.sm),
              const SizedBox(width: 12),
              Text(label, style: typography.titleSmall.text),
              const Spacer(),
              if (phase == .uploading && total != null && total > 0)
                Text(
                  '${(sent / total * 100).clamp(0, 100).toStringAsFixed(0)}%',
                  style: typography.titleSmall.accentText.copyWith(
                    fontFeatures: const [.tabularFigures()],
                  ),
                ),
            ],
          ),
          if (phase == .uploading) ...[
            const SizedBox(height: 12),
            MProgressBar(
              value: (total != null && total > 0) ? sent / total : null,
              height: MProgressBar.thick,
            ),
            const SizedBox(height: 8),
            Text(
              total != null
                  ? '${lanFmtBytes(sent)} / ${lanFmtBytes(total)}'
                  : lanFmtBytes(sent),
              style: typography.bodySmall.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final String message;
  final bool success;

  const _ResultCard.success(this.message) : success = true;

  const _ResultCard.error(this.message) : success = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final ok = context.theme.status(.success);
    final background = success ? ok.subtle : scheme.danger.subtle;
    final style = success
        ? context.theme.typography.bodyMedium.withColor(ok.onSubtle)
        : context.theme.typography.bodyMedium.onDangerSubtle;
    return MSurface(
      key: ValueKey(success ? 'result' : 'error'),
      color: background,
      padding: const .all(16),
      child: Row(
        crossAxisAlignment: .start,
        children: [
          Icon(
            success ? LucideIcons.circleCheck : LucideIcons.circleAlert,
            color: style.color,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: style)),
        ],
      ),
    );
  }
}
