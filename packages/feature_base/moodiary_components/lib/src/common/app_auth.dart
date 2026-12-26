import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

enum SensitiveAction {
  syncKeyChange(LucideIcons.keyRound),
  syncKeyDisable(LucideIcons.shieldOff, destructive: true),
  syncCloudReset(LucideIcons.rotateCcw, destructive: true),
  passcodeDisable(LucideIcons.lockOpen, destructive: true),
  passcodeChange(LucideIcons.keyRound),
  dataExport(LucideIcons.download),
  biometricEnable(LucideIcons.fingerprintPattern),
  lanSend(LucideIcons.radioTower),
  syncConfig(LucideIcons.cloudCog);

  final IconData icon;
  final bool destructive;

  const SensitiveAction(this.icon, {this.destructive = false});

  String title(BuildContext context) => switch (this) {
    syncKeyChange => context.l10n.lock.actionSyncKeyChange,
    syncKeyDisable => context.l10n.lock.actionSyncKeyDisable,
    syncCloudReset => context.l10n.lock.actionSyncCloudReset,
    passcodeDisable => context.l10n.lock.actionPasscodeDisable,
    passcodeChange => context.l10n.lock.actionPasscodeChange,
    dataExport => context.l10n.lock.actionDataExport,
    biometricEnable => context.l10n.lock.actionBiometricEnable,
    lanSend => context.l10n.lock.actionLanSend,
    syncConfig => context.l10n.lock.actionSyncConfig,
  };
}

abstract final class AppAuth {
  static final Object _verified = Object();

  static bool get _insideGuard => Zone.current[_verified] == true;

  static Future<bool> verify(
    BuildContext context,
    SensitiveAction action,
  ) async {
    if (_insideGuard || !AppLockPin.enabled.value) return true;
    final pointer = context.theme.density.mode == .pointer;
    final ok = await MSheet.show<bool>(
      context,
      width: pointer ? 440 : MSheet.regularWidth,
      builder: (ctx) => MSheetScaffold<bool>(
        title: action.title(ctx),
        subtitle: ctx.l10n.lock.authSubtitle,
        icon: action.icon,
        isDestructive: action.destructive,
        showCloseButton: pointer,
        actions: pointer
            ? [MAction(label: ctx.l10n.common.cancel, role: .cancel)]
            : const [],
        child: Padding(
          padding: .symmetric(vertical: pointer ? 16 : 8),
          child: PasscodeGate(
            title: ctx.l10n.lock.prompt,
            onVerified: () => _close(ctx),
          ),
        ),
      ),
    );
    return ok ?? false;
  }

  static void _close(BuildContext ctx) {
    final route = ModalRoute.of<bool>(ctx);
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(ctx);
    if (route.isCurrent) {
      navigator.pop(true);
    } else {
      navigator.removeRoute(route, true);
    }
  }

  static Future<bool> biometric({String? fallback}) async =>
      await BiometricAuth.canCheckBiometrics() &&
      await BiometricAuth.check(
        title: l10n.lock.biometricTitle,
        reason: l10n.lock.biometricReason,
        cancel: l10n.common.cancel,
        fallback: fallback,
      );

  static Future<IconData> get biometricIcon async =>
      await BiometricAuth.usesFace
      ? LucideIcons.scanFace
      : LucideIcons.fingerprintPattern;

  static Future<T?> guard<T>(
    BuildContext context,
    SensitiveAction action,
    Future<T> Function() body,
  ) async {
    if (!await verify(context, action)) return null;
    return runZoned(body, zoneValues: {_verified: true});
  }
}

class PasscodeGate extends ConsumerStatefulWidget {
  final String title;
  final VoidCallback onVerified;

  final bool? biometricAvailable;
  final Future<bool> Function()? canCheckBiometrics, onBiometric;
  final bool autoPromptBiometric;
  const PasscodeGate({
    this.biometricAvailable,
    this.canCheckBiometrics,
    this.onBiometric,
    this.autoPromptBiometric = true,
    super.key,
    required this.title,
    required this.onVerified,
  });

  @override
  ConsumerState<PasscodeGate> createState() => _PasscodeGateState();
}

class _PasscodeGateState extends ConsumerState<PasscodeGate> {
  final _pad = LockPinPadController();
  final _pin = MPinFieldController();
  final _pinFocus = FocusNode();
  String? _error;
  bool _verifying = false;
  bool _authenticating = false;
  bool _done = false;
  Timer? _cooldown;
  bool _lockedOut = false;
  bool _bioReady = false;
  IconData _bioIcon = LucideIcons.fingerprintPattern;

  bool get _biometricEnabled =>
      (Platform.isAndroid ||
          Platform.isIOS ||
          Platform.isMacOS ||
          Platform.isWindows ||
          widget.canCheckBiometrics != null ||
          widget.biometricAvailable != null) &&
      ref.read(kvValueProvider(MoodiaryKVs.supportBiometrics));

  @override
  void initState() {
    super.initState();
    final left = AppLockPin.lockoutLeft();
    if (left > .zero) _startCooldown(left);
    if (_biometricEnabled) {
      unawaited(_initBiometric(autoPrompt: left <= .zero));
    }
  }

  Future<void> _initBiometric({required bool autoPrompt}) async {
    final (canCheck, icon) = await (
      widget.biometricAvailable != null
          ? Future.value(widget.biometricAvailable!)
          : (widget.canCheckBiometrics ?? BiometricAuth.canCheckBiometrics)(),
      widget.onBiometric != null
          ? Future.value(LucideIcons.fingerprintPattern)
          : AppAuth.biometricIcon,
    ).wait;
    if (!mounted || !canCheck) return;
    setState(() {
      _bioReady = true;
      _bioIcon = icon;
    });
    if (autoPrompt && widget.autoPromptBiometric) await _tryBiometric();
  }

  @override
  void dispose() {
    _cooldown?.cancel();
    _pinFocus.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _pass() {
    if (_done) return;
    setState(() => _done = true);
    widget.onVerified();
  }

  Future<void> _tryBiometric() async {
    if (!mounted ||
        _lockedOut ||
        _verifying ||
        _done ||
        _authenticating ||
        !_biometricEnabled) {
      return;
    }
    setState(() => _authenticating = true);
    try {
      final ok =
          await (widget.onBiometric?.call() ??
              AppAuth.biometric(fallback: l10n.lock.biometricUsePasscode));
      if (!mounted || _done || _lockedOut || !ok || !_biometricEnabled) return;
      AppLockPin.resetAttempts();
      _pass();
    } finally {
      if (mounted) setState(() => _authenticating = false);
    }
  }

  String _cooldownText(Duration left) => l10n.lock.cooldown(
    seconds: (left.inMicroseconds / Duration.microsecondsPerSecond).ceil(),
  );

  void _startCooldown(Duration left) {
    _lockedOut = true;
    _error = _cooldownText(left);
    _cooldown?.cancel();
    _cooldown = .periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final left = AppLockPin.lockoutLeft();
      setState(() {
        _lockedOut = left > .zero;
        _error = _lockedOut ? _cooldownText(left) : null;
      });
      if (left == .zero) {
        timer.cancel();
        _refocusPin();
      }
    });
  }

  // The field can't take focus until it is rebuilt as enabled.
  void _refocusPin() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _pinFocus.requestFocus();
  });

  Future<void> _onCompleted(String pin) async {
    if (_verifying || _lockedOut || _done) return;
    setState(() => _verifying = true);
    final result = await AppLockPin.attempt(pin);
    if (!mounted) return;
    setState(() => _verifying = false);
    switch (result) {
      case PinAccepted():
        _pass();
      case PinRejected(:final remaining):
        setState(() => _error = l10n.lock.attemptsLeft(count: remaining));
        _pad.reject();
        _pin.reject();
        _refocusPin();
      case PinLockedOut(:final left):
        _pad.reject();
        _pin.reject();
        setState(() => _startCooldown(left));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bioReady =
        ref.watch(kvValueProvider(MoodiaryKVs.supportBiometrics)) && _bioReady;
    final enabled = !_verifying && !_lockedOut && !_done;
    if (context.theme.density.mode == .pointer) {
      return Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          final keyboard = HardwareKeyboard.instance;
          final composing = _pin.value.composing;
          if (!enabled ||
              event is! KeyDownEvent ||
              (composing.isValid && !composing.isCollapsed) ||
              keyboard.isControlPressed ||
              keyboard.isMetaPressed ||
              keyboard.isAltPressed ||
              keyboard.isShiftPressed) {
            return .ignored;
          }
          final key = event.logicalKey;
          final digit =
              key.keyId >= LogicalKeyboardKey.numpad0.keyId &&
                  key.keyId <= LogicalKeyboardKey.numpad9.keyId
              ? key.keyId - LogicalKeyboardKey.numpad0.keyId
              : key.keyId - LogicalKeyboardKey.digit0.keyId;
          if (digit < 0 || digit > 9) return .ignored;
          if (_pin.text.length < MPinField.defaultLength) {
            final next = '${_pin.text}$digit';
            _pin.value = TextEditingValue(
              text: next,
              selection: TextSelection.collapsed(offset: next.length),
            );
            if (next.length == MPinField.defaultLength) {
              unawaited(_onCompleted(next));
            }
          }
          return .handled;
        },
        child: Column(
          mainAxisSize: .min,
          children: [
            MPinField(
              length: MPinField.defaultLength,
              controller: _pin,
              focusNode: _pinFocus,
              obscureText: true,
              autofocus: true,
              enabled: enabled,
              errorText: _error,
              semanticLabel: widget.title,
              onCompleted: _onCompleted,
            ),
            if (bioReady && !_lockedOut) ...[
              const SizedBox(height: 16),
              MButton(
                variant: .neutral,
                icon: Icon(_bioIcon, size: context.theme.density.icon),
                label: context.theme.platform == TargetPlatform.windows
                    ? context.l10n.lock.windowsHelloTitle
                    : context.l10n.lock.touchIdTitle,
                onPressed: enabled && !_authenticating ? _tryBiometric : null,
              ),
            ],
          ],
        ),
      );
    }
    return LockPinPad(
      controller: _pad,
      title: widget.title,
      error: _error,
      enabled: enabled,
      autofocus: true,
      showBiometric: bioReady && !_lockedOut,
      onBiometric: _authenticating ? null : _tryBiometric,
      biometricIcon: _bioIcon,
      onCompleted: _onCompleted,
    );
  }
}
