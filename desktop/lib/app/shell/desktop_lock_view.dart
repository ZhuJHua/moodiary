import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class DesktopLockPage extends StatelessWidget {
  const DesktopLockPage({super.key, this.lockType});

  factory DesktopLockPage.fromRoute(GoRouterState state) =>
      DesktopLockPage(lockType: state.params['lock_type'] as String?);

  final String? lockType;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (lockType != 'pause') {
          SystemNavigator.pop();
        }
      },
      child: DesktopLockView(
        reason: context.l10n.desktop.lockReasonLaunch,
        onVerified: () {
          if (lockType == 'pause') {
            Navigator.of(context).pop();
          } else {
            const DiaryHomeRoute().go(context);
          }
        },
      ),
    );
  }
}

class DesktopLockView extends StatefulWidget {
  const DesktopLockView({
    super.key,
    required this.reason,
    required this.onVerified,
    this.biometricAvailable,
    this.onBiometric,
    this.autoPromptBiometric = true,
  });

  final String reason;
  final VoidCallback onVerified;
  final bool? biometricAvailable;
  final Future<bool> Function()? onBiometric;
  final bool autoPromptBiometric;

  @override
  State<DesktopLockView> createState() => _DesktopLockViewState();
}

class _DesktopLockViewState extends State<DesktopLockView> {
  final _pin = MPinFieldController();
  String? _error;
  bool _verifying = false;
  bool _done = false;
  Timer? _cooldown;
  bool _lockedOut = false;
  IconData _bioIcon = LucideIcons.fingerprintPattern;

  bool get _biometric =>
      widget.biometricAvailable ??
      ((Platform.isMacOS || Platform.isWindows) &&
          MoodiaryKVs.supportBiometrics.get() == true);

  @override
  void initState() {
    super.initState();
    if (_biometric && widget.biometricAvailable == null) {
      AppAuth.biometricIcon.then((icon) {
        if (mounted) setState(() => _bioIcon = icon);
      });
    }
    final left = AppLockPin.lockoutLeft();
    if (left > Duration.zero) {
      _startCooldown(left);
    } else if (_biometric && widget.autoPromptBiometric) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  @override
  void dispose() {
    _cooldown?.cancel();
    _pin.dispose();
    super.dispose();
  }

  void _pass() {
    if (_done) return;
    setState(() => _done = true);
    widget.onVerified();
  }

  Future<void> _tryBiometric() async {
    if (_lockedOut || _verifying || _done || !mounted) return;
    final ok = await (widget.onBiometric != null
        ? widget.onBiometric!()
        : AppAuth.biometric(fallback: l10n.lock.biometricUsePasscode));
    if (!ok || !mounted) return;
    AppLockPin.resetAttempts();
    _pass();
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
      if (remaining == Duration.zero) timer.cancel();
    });
  }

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
        _pin.reject();
      case PinLockedOut(:final left):
        _pin.reject();
        setState(() => _startCooldown(left));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final density = theme.density;
    final t = context.l10n;
    final mac = theme.platform == TargetPlatform.macOS;
    final bioLabel = mac
        ? t.desktop.lockTouchIdTitle
        : t.desktop.lockWindowsHelloTitle;

    return ColoredBox(
      color: colors.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 24, 32, 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: MuiShape.decoration(
                  color: colors.fill,
                  borderRadius: BorderRadius.circular(MuiRadius.forHeight(56)),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Center(
                    child: Icon(
                      _done ? LucideIcons.lockOpen : LucideIcons.lock,
                      size: 26,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                t.desktop.lockTitle,
                textAlign: TextAlign.center,
                style: typography.titleLarge.emphasized.text,
              ),
              const SizedBox(height: 4),
              Text(
                widget.reason,
                textAlign: TextAlign.center,
                style: typography.bodyMedium.textMuted,
              ),
              const SizedBox(height: 24),
              MPinField(
                length: MPinField.defaultLength,
                controller: _pin,
                obscureText: true,
                autofocus: true,
                enabled: !_verifying && !_lockedOut && !_done,
                errorText: _error,
                semanticLabel: t.desktop.lockPinSubtitle,
                onCompleted: _onCompleted,
              ),
              if (_biometric && !_lockedOut) ...[
                const SizedBox(height: 24),
                MInkWell(
                  borderRadius: BorderRadius.circular(
                    MuiRadius.forHeight(density.controlMd),
                  ),
                  backgroundColor: colors.fill,
                  hoverColor: colors.fillHover,
                  pressedColor: colors.fillPressed,
                  onTap: _tryBiometric,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: density.controlMd),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          Icon(
                            _bioIcon,
                            size: density.icon,
                            color: colors.text,
                          ),
                          Text(bioLabel, style: typography.bodyMedium.text),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
