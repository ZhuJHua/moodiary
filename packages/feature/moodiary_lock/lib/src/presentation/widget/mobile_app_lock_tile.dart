import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'set_password_sheet.dart';

class MobileAppLockTile extends ConsumerStatefulWidget {
  const MobileAppLockTile({super.key});

  @override
  ConsumerState<MobileAppLockTile> createState() => _MobileAppLockTileState();
}

class _MobileAppLockTileState extends ConsumerState<MobileAppLockTile> {
  bool _lockBusy = false;
  bool _biometricBusy = false;

  late final _biometricsSupported = BiometricAuth.canCheckBiometrics();

  Future<void> _toggleLock(bool value) async {
    if (_lockBusy) return;
    setState(() => _lockBusy = true);
    try {
      if (value) {
        await MSheet.show<void>(
          context,
          builder: (_) => const SetPasswordSheet(),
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
        builder: (_) => const SetPasswordSheet(change: true),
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
    final bio = ref.watch(kvValueProvider(MoodiaryKVs.supportBiometrics));
    return MListSubgroup(
      parent: MListTile.switchTile(
        title: context.l10n.lock.title,
        subtitle: context.l10n.lock.subtitle,
        leading: const Icon(LucideIcons.lock),
        value: lock,
        busy: _lockBusy,
        onChanged: _toggleLock,
      ),
      children: [
        if (lock) ...[
          MListTile(
            title: context.l10n.lock.changePassword,
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: _changePassword,
          ),
          MListTile.switchTile(
            title: context.l10n.lock.lockNow,
            subtitle: context.l10n.lock.lockNowSubtitle,
            value: ref.watch(kvValueProvider(MoodiaryKVs.lockNow)),
            onChanged: MoodiaryKVs.lockNow.set,
          ),
          FutureBuilder<bool>(
            future: _biometricsSupported,
            builder: (context, snapshot) => snapshot.data == true
                ? MListTile.switchTile(
                    title: context.l10n.lock.biometric,
                    subtitle: context.l10n.lock.biometricSubtitle,
                    value: bio,
                    busy: _biometricBusy,
                    onChanged: _toggleBiometric,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }
}
