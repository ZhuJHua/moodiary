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
    final type = context.theme.typography;
    final d = context.l10n.desktop;
    void copyPin() => _copy(_service.pin, t.lanPinCopied);
    return DesktopSettingsPage(
      parents: [context.l10n.desktop.settingsSyncAndBackup],
      title: t.lanReceiveTitle,
      slivers: [
        SliverToBoxAdapter(
          child: _startError != null
              ? MCallout(level: .error, message: _startError!)
              : !_ready
              ? const Center(child: MSpinner())
              : MListGroup(
                  children: [
                    MListHeader(
                      title: t.lanPin,
                      first: true,
                      trailing: _state is LanReceiveWaiting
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
                                  t.lanWaiting,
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
                          if (_state is! LanReceiveWaiting)
                            _StatusLine(state: _state),
                          Row(
                            spacing: 12,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: .scaleDown,
                                  child: LanPinBoxes(
                                    pin: _service.pin,
                                    onTap: copyPin,
                                  ),
                                ),
                              ),
                              MIconButton(
                                tooltip: d.copyPin,
                                icon: const Icon(LucideIcons.copy, size: 16),
                                onPressed: copyPin,
                              ),
                            ],
                          ),
                          Text(d.lanPairHint, style: type.bodySmall.textMuted),
                        ],
                      ),
                    ),
                    MListHeader(title: d.lanInfo),
                    Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        if (_ips.isEmpty)
                          Text(
                            t.lanNoWifi,
                            style:
                                context.theme.typography.bodyMedium.dangerText,
                          )
                        else
                          MListGroup(
                            children: [
                              for (final (i, ip) in _ips.indexed)
                                Builder(
                                  builder: (context) {
                                    final address =
                                        _service.port == lanDefaultPort
                                        ? ip
                                        : '$ip:${_service.port}';
                                    final title = _ips.length > 1
                                        ? '${t.lanLocalAddress} ${i + 1}'
                                        : t.lanLocalAddress;
                                    return MListTile(
                                      title: title,
                                      secondaryTrailing: Text(
                                        address,
                                        style: type.bodyMedium.textMuted
                                            .copyWith(fontFamily: "monospace"),
                                      ),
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
                        Padding(
                          padding: const .symmetric(horizontal: 8),
                          child: Text(
                            t.lanReceiveHint,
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
