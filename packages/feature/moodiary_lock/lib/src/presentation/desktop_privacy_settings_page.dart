import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'desktop_idle_lock.dart';
import 'widget/set_password_sheet.dart';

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

  Future<void> _toggleLock(bool value) async {
    if (_lockBusy) return;
    _lockBusy = true;
    try {
      if (value) {
        await MSheet.show<void>(
          context,
          width: 440,
          builder: (_) => const SetPasswordSheet(),
        );
      } else {
        if (!await AppAuth.verify(context, .passcodeDisable)) return;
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
    if (!await AppAuth.verify(context, .passcodeChange)) return;
    if (!mounted) return;
    await MSheet.show<void>(
      context,
      width: 440,
      builder: (_) => const SetPasswordSheet(change: true),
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
      if (!await AppAuth.verify(context, .biometricEnable)) return;
      if (await AppAuth.biometric()) {
        MoodiaryKVs.supportBiometrics.set(true);
      }
    } finally {
      _biometricBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockEnabled = ref.watch(appLockEnabledProvider);
    final bioEnabled = ref.watch(
      kvValueProvider(MoodiaryKVs.supportBiometrics),
    );
    final rawIdleMinutes = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopLockMinutes),
    );
    final idleMinutes = idleLockMinutes(rawIdleMinutes);
    final lockOnSleep = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopLockOnSleep),
    );

    return DesktopSettingsPage(
      title: context.l10n.app.settingsPrivacyAndLock,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.lock.sectionAppLock,
          children: [
            MListSubgroup(
              parent: MListTile.switchTile(
                title: context.l10n.lock.enableTitle,
                value: lockEnabled,
                onChanged: _toggleLock,
              ),
              children: [
                if (lockEnabled) ...[
                  MListTile(
                    title: context.l10n.lock.changePasscodeShort,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: _changePassword,
                  ),
                  if (_biometricsSupported)
                    MListTile.switchTile(
                      title: context.theme.platform == TargetPlatform.windows
                          ? context.l10n.lock.windowsHelloTitle
                          : context.l10n.lock.touchIdTitle,
                      value: bioEnabled,
                      onChanged: _toggleBiometric,
                    ),
                  MListTile.select<int>(
                    title: context.l10n.lock.idleLock,
                    value: idleMinutes,
                    options: [
                      for (final n in idleLockOptions)
                        MSelectOption(
                          value: n,
                          label: context.l10n.lock.idleMinutes(count: n),
                        ),
                    ],
                    onChanged: MoodiaryKVs.desktopLockMinutes.set,
                  ),
                  MListTile.switchTile(
                    title: context.l10n.lock.onSleepTitle,
                    value: lockOnSleep,
                    onChanged: MoodiaryKVs.desktopLockOnSleep.set,
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
