import 'dart:async';

import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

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
        reason: context.l10n.lock.reasonLaunch,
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

class DesktopLockView extends StatelessWidget {
  const DesktopLockView({
    super.key,
    required this.reason,
    required this.onVerified,
    this.biometricAvailable,
    this.canCheckBiometrics,
    this.onBiometric,
    this.autoPromptBiometric = true,
  });

  final String reason;
  final VoidCallback onVerified;
  final bool? biometricAvailable;
  final Future<bool> Function()? canCheckBiometrics;
  final Future<bool> Function()? onBiometric;
  final bool autoPromptBiometric;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return ColoredBox(
      color: theme.colors.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon(LucideIcons.lock, size: 32, color: theme.colors.textMuted),
              const SizedBox(height: 24),
              Text(
                context.l10n.lock.lockedTitle,
                style: theme.typography.titleLarge.emphasized.text,
              ),
              const SizedBox(height: 6),
              Text(
                reason,
                textAlign: .center,
                style: theme.typography.bodyMedium.textMuted,
              ),
              const SizedBox(height: 24),
              PasscodeGate(
                key: ValueKey(biometricAvailable),
                title: context.l10n.lock.pinSubtitle,
                onVerified: onVerified,
                biometricAvailable: biometricAvailable,
                canCheckBiometrics: canCheckBiometrics,
                onBiometric: onBiometric,
                autoPromptBiometric: autoPromptBiometric,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
