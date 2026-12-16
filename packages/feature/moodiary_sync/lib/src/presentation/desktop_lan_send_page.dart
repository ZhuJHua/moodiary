part of 'lan_send_page.dart';

class DesktopLanSendPage extends LanSendPage {
  const DesktopLanSendPage({super.key});
  @override
  ConsumerState<LanSendPage> createState() => _DesktopLanSendPageState();
}

class _DesktopLanSendPageState extends _LanSendPageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n.sync;
    return DesktopSettingsPage(
      parents: [context.l10n.desktop.settingsSyncAndBackup],
      title: t.lanSendTitle,
      footer: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                t.lanTransferEncrypted,
                style: context.theme.typography.bodySmall.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            MButton(
              label: t.lanSendAction,
              onPressed: _running ? null : _send,
              icon: const Icon(LucideIcons.send, size: 16),
            ),
          ],
        ),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: .stretch,
              children: [
                Text(
                  t.lanSendIntro,
                  style: context.theme.typography.bodySmall.textMuted,
                ),
                MListHeader(title: t.lanNearbyDevices),
                if (_peers.isEmpty)
                  MListTile(title: t.lanSearching, trailing: const MSpinner())
                else
                  for (final peer in _peers)
                    MListTile(
                      title: peer.name,
                      subtitle: peer.compatible
                          ? _peerAddress(peer)
                          : t.lanPeerIncompatible(
                              version: lanDisplayVersion(peer.version),
                            ),
                      trailing:
                          _peerAddress(peer) == _hostController.text.trim()
                          ? Icon(
                              LucideIcons.check,
                              color: context.theme.colors.accentText,
                            )
                          : null,
                      onTap: !_running && peer.compatible
                          ? () => _pickPeer(peer)
                          : null,
                    ),
                const SizedBox(height: 24),
                MField(
                  label: t.lanReceiverAddress,
                  controller: _hostController,
                  enabled: !_running,
                  keyboardType: .url,
                  hintText: t.lanAddressHint,
                ),
                MListHeader(title: t.lanPin),
                LanPinInput(controller: _pinController, enabled: !_running),
                const SizedBox(height: 8),
                Text(
                  t.lanPinHint,
                  style: context.theme.typography.bodySmall.textMuted,
                  textAlign: .center,
                ),
                if (_running)
                  _ProgressCard(progress: _progress)
                else if (_result != null)
                  _ResultCard.success(_result!)
                else if (_error != null)
                  _ResultCard.error(_error!),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
