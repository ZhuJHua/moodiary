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
            MButton(label: t.lanSendAction, onPressed: _running ? null : _send),
          ],
        ),
      ),
      slivers: [
        MSliverSettingGroup(
          title: t.lanNearbyDevices,
          first: true,
          showLeadingIcons: true,
          dividerIndent: MListTile.leadingTextInsetOf(context),
          trailing: Text(
            context.l10n.desktop.lanDiscovery,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          children: [
            if (_peers.isEmpty)
              MListTile(title: t.lanSearching, trailing: const MSpinner())
            else
              for (final peer in _peers)
                MListTile(
                  leading: const Icon(LucideIcons.monitor, size: 16),
                  title: peer.name,
                  subtitle: peer.compatible
                      ? _peerAddress(peer)
                      : t.lanPeerIncompatible(
                          version: lanDisplayVersion(peer.version),
                        ),
                  trailing: _peerAddress(peer) == _hostController.text.trim()
                      ? Icon(
                          LucideIcons.check,
                          color: context.theme.colors.accentText,
                        )
                      : null,
                  onTap: !_running && peer.compatible
                      ? () => _pickPeer(peer)
                      : null,
                ),
          ],
        ),
        SliverToBoxAdapter(
          child: MListGroup(
            children: [
              MListHeader(title: context.l10n.desktop.lanPair),
              Padding(
                padding: const .fromLTRB(8, 12, 8, 0),
                child: Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    MField(
                      label: t.lanReceiverAddress,
                      controller: _hostController,
                      enabled: !_running,
                      keyboardType: .url,
                      hintText: t.lanAddressHint,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          t.lanPin,
                          style: context.theme.typography.bodySmall.textMuted,
                        ),
                        Expanded(
                          child: Text(
                            t.lanPinHint,
                            style: context.theme.typography.bodySmall.textMuted,
                            textAlign: .end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: .centerLeft,
                      child: MPinField(
                        controller: _pinController,
                        enabled: !_running,
                        length: 6,
                        obscureText: false,
                        groupSize: 3,
                        groupSpacing: 24,
                        spacing: 8,
                        cellHeight: 52,
                        semanticLabel: t.lanPin,
                      ),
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
            ],
          ),
        ),
      ],
    );
  }
}
