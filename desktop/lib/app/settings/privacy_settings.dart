import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'settings_page.dart';

const List<int> _kIdleLockMinuteOptions = [1, 5, 15, 30];

class DesktopPrivacySettingsPage extends ConsumerStatefulWidget {
  const DesktopPrivacySettingsPage({super.key, this.biometricsSupported});

  final bool? biometricsSupported;

  @override
  ConsumerState<DesktopPrivacySettingsPage> createState() =>
      _DesktopPrivacySettingsPageState();
}

class _DesktopPrivacySettingsPageState
    extends ConsumerState<DesktopPrivacySettingsPage> {
  bool _lockBusy = false;
  bool _biometricBusy = false;
  bool? _biometricsDetected;

  @override
  void initState() {
    super.initState();
    if (widget.biometricsSupported == null) {
      BiometricAuth.canCheckBiometrics().then((supported) {
        if (mounted) setState(() => _biometricsDetected = supported);
      });
    }
  }

  bool get _biometricsSupported =>
      widget.biometricsSupported ?? _biometricsDetected ?? false;

  Future<bool> _verifyCurrentPin(SensitiveAction action) async {
    if (!AppLockPin.enabled.value) return true;
    final ok = await MSheet.show<bool>(
      context,
      width: 440,
      builder: (_) => _DesktopVerifyPinSheet(action: action),
    );
    return ok ?? false;
  }

  Future<void> _toggleLock(bool value) async {
    if (_lockBusy) return;
    _lockBusy = true;
    try {
      if (value) {
        await MSheet.show<void>(
          context,
          width: 440,
          builder: (_) => const _DesktopSetPinSheet(),
        );
      } else {
        if (!await _verifyCurrentPin(.passcodeDisable)) return;
        await AppLockPin.clear();
        if (mounted) ref.invalidate(appLockEnabledProvider);
        MoodiaryKVs.supportBiometrics.set(false);
        MoodiaryKVs.lockNow.set(false);
        toast.success(message: l10n.lock.turnedOff);
      }
    } finally {
      _lockBusy = false;
    }
  }

  Future<void> _changePassword() async {
    if (!await _verifyCurrentPin(.passcodeChange)) return;
    if (!mounted) return;
    await MSheet.show<void>(
      context,
      width: 440,
      builder: (_) => const _DesktopSetPinSheet(change: true),
    );
  }

  Future<void> _toggleBiometric(bool value) async {
    if (_biometricBusy) return;
    if (!value) {
      MoodiaryKVs.supportBiometrics.set(false);
      return;
    }
    _biometricBusy = true;
    try {
      if (!await _verifyCurrentPin(.biometricEnable)) return;
      if (await AppAuth.biometric()) {
        MoodiaryKVs.supportBiometrics.set(true);
      }
    } finally {
      _biometricBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final colors = theme.colors;
    final mac = theme.platform == TargetPlatform.macOS;
    final lockEnabled = ref.watch(appLockEnabledProvider);
    final bioEnabled = ref.watch(
      kvValueProvider(MoodiaryKVs.supportBiometrics),
    );
    final rawIdleMinutes = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopLockMinutes),
    );
    final idleMinutes = _kIdleLockMinuteOptions.contains(rawIdleMinutes)
        ? rawIdleMinutes
        : MoodiaryKVs.desktopLockMinutes.defaultValue!;
    final lockOnSleep = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopLockOnSleep),
    );

    return DesktopSettingsPage(
      title: t.desktop.settingsPrivacyAndLock,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: t.desktop.lockSectionAppLock,
          children: [
            MListTile.switchTile(
              title: t.desktop.lockEnableTitle,
              subtitle: t.desktop.lockEnableSubtitle,
              value: lockEnabled,
              onChanged: _toggleLock,
            ),
            if (lockEnabled) ...[
              MListTile(
                title: t.desktop.lockChangePassword,
                trailing: Icon(
                  LucideIcons.chevronRight,
                  color: colors.textMuted,
                ),
                onTap: _changePassword,
              ),
              if (_biometricsSupported)
                MListTile.switchTile(
                  title: mac
                      ? t.desktop.lockTouchIdTitle
                      : t.desktop.lockWindowsHelloTitle,
                  value: bioEnabled,
                  onChanged: _toggleBiometric,
                ),
            ],
          ],
        ),
        MSliverSettingGroup(
          title: t.desktop.lockSectionAutoLock,
          children: [
            Opacity(
              opacity: lockEnabled ? 1 : theme.states.disabledOpacity,
              child: MListTile.select<int>(
                title: t.desktop.idleLock,
                value: idleMinutes,
                options: [
                  for (final n in _kIdleLockMinuteOptions)
                    MSelectOption(
                      value: n,
                      label: t.desktop.minutes(count: n),
                    ),
                ],
                onChanged: lockEnabled
                    ? MoodiaryKVs.desktopLockMinutes.set
                    : null,
              ),
            ),
            Opacity(
              opacity: lockEnabled ? 1 : theme.states.disabledOpacity,
              child: MListTile.switchTile(
                title: t.desktop.lockOnSleepTitle,
                subtitle: t.desktop.lockOnSleepSubtitle,
                value: lockOnSleep,
                onChanged: lockEnabled
                    ? MoodiaryKVs.desktopLockOnSleep.set
                    : null,
              ),
            ),
          ],
        ),
        if (!lockEnabled)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                _biometricsSupported
                    ? t.desktop.lockRulesBio(
                        method: mac ? 'Touch ID' : 'Windows Hello',
                      )
                    : t.desktop.lockRules,
                style: theme.typography.bodySmall.textMuted,
              ),
            ),
          ),
      ],
    );
  }
}

class _DesktopSetPinSheet extends ConsumerStatefulWidget {
  const _DesktopSetPinSheet({this.change = false});

  final bool change;

  @override
  ConsumerState<_DesktopSetPinSheet> createState() =>
      _DesktopSetPinSheetState();
}

class _DesktopSetPinSheetState extends ConsumerState<_DesktopSetPinSheet> {
  final _pin = MPinFieldController();
  String? _first;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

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
      _pin.clear();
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
        _pin.reject();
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
      _pin.reject();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final prompt = switch ((_first == null, widget.change)) {
      (true, false) => t.lock.setPassword,
      (true, true) => t.lock.enterNew,
      (false, false) => t.lock.confirmPassword,
      (false, true) => t.lock.confirmNew,
    };

    return MSheetScaffold<void>(
      icon: LucideIcons.lockKeyhole,
      title: widget.change
          ? t.desktop.lockChangePassword
          : t.desktop.lockEnableTitle,
      subtitle: t.desktop.pinStep(prompt: prompt, step: _first == null ? 1 : 2),
      showCloseButton: true,
      actions: [MAction(label: t.common.cancel, role: .cancel)],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: .min,
          spacing: 14,
          children: [
            MPinField(
              length: MPinField.defaultLength,
              controller: _pin,
              obscureText: true,
              autofocus: true,
              enabled: !_saving,
              errorText: _error,
              semanticLabel: prompt,
              onCompleted: _onCompleted,
            ),
            Text(
              _first == null ? t.desktop.pinNext : t.desktop.pinConfirm,
              style: context.theme.typography.bodySmall.textMuted,
              textAlign: .center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopVerifyPinSheet extends StatefulWidget {
  const _DesktopVerifyPinSheet({required this.action});

  final SensitiveAction action;

  @override
  State<_DesktopVerifyPinSheet> createState() => _DesktopVerifyPinSheetState();
}

class _DesktopVerifyPinSheetState extends State<_DesktopVerifyPinSheet> {
  final _pin = MPinFieldController();
  String? _error;
  final _focus = FocusNode();
  bool _verifying = false;
  bool _lockedOut = false;
  Timer? _cooldown;

  @override
  void initState() {
    super.initState();
    final left = AppLockPin.lockoutLeft();
    if (left > Duration.zero) {
      _startCooldown(left);
    }
  }

  @override
  void dispose() {
    _cooldown?.cancel();
    _focus.dispose();
    _pin.dispose();
    super.dispose();
  }

  String _cooldownText(Duration left) => l10n.lock.cooldown(
    seconds: (left.inMicroseconds / Duration.microsecondsPerSecond).ceil(),
  );

  void _startCooldown(Duration left) {
    _lockedOut = true;
    _error = _cooldownText(left);
    _cooldown?.cancel();
    _cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = AppLockPin.lockoutLeft();
      setState(() {
        _lockedOut = remaining > Duration.zero;
        _error = _lockedOut ? _cooldownText(remaining) : null;
      });
      if (!_lockedOut) {
        timer.cancel();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focus.requestFocus();
        });
      }
    });
  }

  Future<void> _onCompleted(String pin) async {
    if (_verifying || _lockedOut) return;
    setState(() => _verifying = true);
    final result = await AppLockPin.attempt(pin);
    if (!mounted) return;
    setState(() => _verifying = false);
    switch (result) {
      case PinAccepted():
        final route = ModalRoute.of<bool>(context);
        if (route != null && route.isActive) {
          final navigator = Navigator.of(context);
          if (route.isCurrent) {
            navigator.pop(true);
          } else {
            navigator.removeRoute(route, true);
          }
        }
      case PinRejected(:final remaining):
        setState(() => _error = l10n.lock.attemptsLeft(count: remaining));
        _pin.reject();
      case PinLockedOut(:final left):
        _pin.reject();
        setState(() => _startCooldown(left));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MSheetScaffold<bool>(
      title: switch (widget.action) {
        .passcodeDisable => context.l10n.desktop.disableLock,
        .passcodeChange => context.l10n.desktop.lockChangePassword,
        _ => widget.action.title,
      },
      subtitle: _lockedOut
          ? context.l10n.lock.authSubtitle
          : context.l10n.desktop.pinVerify,
      showCloseButton: true,
      actions: [MAction(label: context.l10n.common.cancel, role: .cancel)],
      icon: widget.action.icon,
      isDestructive: widget.action.destructive,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: .min,
          spacing: 14,
          children: [
            MPinField(
              length: MPinField.defaultLength,
              controller: _pin,
              obscureText: true,
              autofocus: true,
              focusNode: _focus,
              enabled: !_verifying && !_lockedOut,
              errorText: _error,
              semanticLabel: context.l10n.lock.prompt,
              onCompleted: _onCompleted,
            ),
            Text(
              _lockedOut
                  ? context.l10n.desktop.pinWait
                  : context.l10n.desktop.pinLimit,
              style: context.theme.typography.bodySmall.textMuted,
              textAlign: .center,
            ),
          ],
        ),
      ),
    );
  }
}
