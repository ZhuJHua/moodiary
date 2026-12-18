import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class AppLockTile extends ConsumerStatefulWidget {
  const AppLockTile({super.key, this.lockPolicy});

  final Widget? lockPolicy;

  @override
  ConsumerState<AppLockTile> createState() => _AppLockTileState();
}

class _AppLockTileState extends ConsumerState<AppLockTile> {
  bool _lockBusy = false;
  bool _biometricBusy = false;

  late final Future<IconData?> _bioIcon = () async {
    final (supported, icon) = await (
      BiometricAuth.canCheckBiometrics(),
      AppAuth.biometricIcon,
    ).wait;
    return supported ? icon : null;
  }();

  Future<void> _toggleLock(bool value) async {
    if (_lockBusy) return;
    setState(() => _lockBusy = true);
    try {
      if (value) {
        await MSheet.show<void>(
          context,
          builder: (_) => const _SetPasswordSheet(),
        );
      } else {
        await AppAuth.guard(context, .passcodeDisable, _disable);
      }
    } finally {
      if (mounted) setState(() => _lockBusy = false);
    }
  }

  Future<void> _disable() async {
    await AppLockPin.clear();
    if (mounted) ref.invalidate(appLockEnabledProvider);
    MoodiaryKVs.supportBiometrics.set(false);
    MoodiaryKVs.lockNow.set(false);
    toast.success(message: l10n.lock.turnedOff);
  }

  Future<void> _changePassword() async {
    await AppAuth.guard(
      context,
      .passcodeChange,
      () => MSheet.show<void>(
        context,
        builder: (_) => const _SetPasswordSheet(change: true),
      ),
    );
  }

  Future<void> _toggleBiometric(bool value) async {
    if (_biometricBusy) return;
    if (!value) {
      MoodiaryKVs.supportBiometrics.set(false);
      return;
    }
    setState(() => _biometricBusy = true);
    try {
      await AppAuth.guard(context, .biometricEnable, () async {
        if (await AppAuth.biometric()) MoodiaryKVs.supportBiometrics.set(true);
      });
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockEnabledProvider);
    return FutureBuilder<IconData?>(
      future: _bioIcon,
      builder: (context, snapshot) {
        final rows = <Widget>[
          MListTile.switchTile(
            title: context.l10n.lock.title,
            subtitle: context.l10n.lock.subtitle,
            leading: const Icon(LucideIcons.lock),
            value: lock,
            busy: _lockBusy,
            onChanged: _toggleLock,
          ),
          if (lock) ...[
            MListTile(
              title: context.l10n.lock.changePassword,
              leading: const Icon(LucideIcons.keyRound),
              onTap: _changePassword,
            ),
            widget.lockPolicy ??
                ValueListenableBuilder(
                  valueListenable: MoodiaryKVs.lockNow.getNotifier(),
                  builder: (context, lockNow, _) {
                    return MListTile.switchTile(
                      title: context.l10n.lock.lockNow,
                      subtitle: context.l10n.lock.lockNowSubtitle,
                      leading: const Icon(LucideIcons.lockKeyhole),
                      value: lockNow,
                      onChanged: (v) => MoodiaryKVs.lockNow.set(v),
                    );
                  },
                ),
            if (snapshot.data case final icon?)
              ValueListenableBuilder(
                valueListenable: MoodiaryKVs.supportBiometrics.getNotifier(),
                builder: (context, bio, _) {
                  return MListTile.switchTile(
                    title: context.l10n.lock.biometric,
                    subtitle: context.l10n.lock.biometricSubtitle,
                    leading: Icon(icon),
                    value: bio,
                    busy: _biometricBusy,
                    onChanged: _toggleBiometric,
                  );
                },
              ),
          ],
        ];
        return Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const MListDivider(),
              rows[i],
            ],
          ],
        );
      },
    );
  }
}

class _SetPasswordSheet extends ConsumerStatefulWidget {
  final bool change;

  const _SetPasswordSheet({this.change = false});

  @override
  ConsumerState<_SetPasswordSheet> createState() => _SetPasswordSheetState();
}

class _SetPasswordSheetState extends ConsumerState<_SetPasswordSheet> {
  final _pad = LockPinPadController();
  String? _first;
  String? _error;
  bool _saving = false;

  Future<bool> _save(String pin) async {
    try {
      await AppLockPin.set(pin);
      if (mounted) ref.invalidate(appLockEnabledProvider);
      return true;
    } catch (e, s) {
      logger.e('访问密码：写入 PIN 失败', error: e, stackTrace: s);
      return false;
    }
  }

  Future<void> _onCompleted(String pin) async {
    if (_saving) return;
    if (_first == null) {
      setState(() {
        _first = pin;
        _error = null;
      });
      _pad.clear();
      return;
    }
    if (pin == _first) {
      final route = ModalRoute.of(context);
      setState(() => _saving = true);
      final saved = await _save(pin);
      if (!mounted) return;
      if (!saved) {
        setState(() {
          _saving = false;
          _first = null;
          _error = context.l10n.lock.saveFailed;
        });
        _pad.reject();
        return;
      }
      if (route != null && route.isActive) {
        final navigator = Navigator.of(context);
        if (route.isCurrent) {
          navigator.pop();
        } else {
          navigator.removeRoute(route);
        }
      }
      toast.success(
        message: widget.change
            ? context.l10n.lock.passwordChanged
            : context.l10n.lock.turnedOn,
      );
    } else {
      setState(() {
        _first = null;
        _error = context.l10n.lock.mismatch;
      });
      _pad.reject();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MSheetScaffold<void>(
      icon: LucideIcons.lockKeyhole,
      title: context.l10n.lock.title,
      child: Padding(
        padding: const .symmetric(vertical: 8),
        child: LockPinPad(
          controller: _pad,
          autofocus: true,
          enabled: !_saving,
          title: switch ((_first == null, widget.change)) {
            (true, false) => context.l10n.lock.setPassword,
            (true, true) => context.l10n.lock.enterNew,
            (false, false) => context.l10n.lock.confirmPassword,
            (false, true) => context.l10n.lock.confirmNew,
          },
          error: _error,
          onCompleted: _onCompleted,
        ),
      ),
    );
  }
}
