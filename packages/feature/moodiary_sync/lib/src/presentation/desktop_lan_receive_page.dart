part of 'lan_receive_page.dart';

class DesktopLanReceivePage extends LanReceivePage {
  const DesktopLanReceivePage({super.key});
  @override
  ConsumerState<LanReceivePage> createState() => _DesktopLanReceivePageState();
}

class _DesktopLanReceivePageState extends _LanReceivePageState {
  @override
  Widget build(BuildContext context) {
    final t = context.l10n.sync;
    return DesktopSettingsPage(
      parents: [context.l10n.desktop.settingsSyncAndBackup],
      title: t.lanReceiveTitle,
      slivers: [
        SliverToBoxAdapter(
          child: _startError != null
              ? MCallout(level: .error, message: _startError!)
              : !_ready
              ? const Center(child: MSpinner())
              : Column(
                  crossAxisAlignment: .stretch,
                  children: [
                    Center(child: _StatusLine(state: _state)),
                    MListHeader(title: t.lanPin),
                    LanPinBoxes(
                      pin: _service.pin,
                      onTap: () => _copy(_service.pin, t.lanPinCopied),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t.lanPinHelp,
                      style: context.theme.typography.bodySmall.textMuted,
                      textAlign: .center,
                    ),
                    MListHeader(title: t.lanLocalAddress),
                    if (_ips.isEmpty)
                      Text(
                        t.lanNoWifi,
                        style: context.theme.typography.bodyMedium.dangerText,
                      )
                    else
                      MListGroup(
                        children: [
                          for (final ip in _ips)
                            Builder(
                              builder: (context) {
                                final address = _service.port == lanDefaultPort
                                    ? ip
                                    : '$ip:${_service.port}';
                                return MListTile(
                                  title: address,
                                  trailing: const Icon(
                                    LucideIcons.copy,
                                    size: 16,
                                  ),
                                  onTap: () =>
                                      _copy(address, t.lanAddressCopied),
                                );
                              },
                            ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Text(
                      t.lanReceiveHint,
                      style: context.theme.typography.bodySmall.textMuted,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
