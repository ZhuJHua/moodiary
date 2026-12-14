import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart' show editorRoutes;
import 'package:moodiary_export/moodiary_export.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_mcp/moodiary_mcp.dart';
import 'package:moodiary_media/moodiary_media.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:url_launcher/url_launcher.dart';

const List<int> _kIdleLockMinuteOptions = [1, 5, 15, 30];

/// Owns its router and navigator. Callers can request a category without
/// installing settings routes in the host window.
class DesktopSettingsView extends StatefulWidget {
  const DesktopSettingsView({
    super.key,
    this.request,
    this.biometricsSupported,
  });

  final ({String path, int sequence})? request;
  final bool? biometricsSupported;

  static const appearance = '/setting/appearance';
  static const privacy = '/setting/privacy';

  @override
  State<DesktopSettingsView> createState() => _DesktopSettingsViewState();
}

class _DesktopSettingsViewState extends State<DesktopSettingsView> {
  late String _activePath =
      widget.request?.path ?? DesktopSettingsView.appearance;

  late final router = GoRouter(
    initialLocation: _activePath,
    overridePlatformDefaultLocation: true,
    requestFocus: false,
    routes: [
      moodiaryRoute(
        path: DesktopSettingsView.appearance,
        builder: (_, _) => const _AppearanceSettings(),
      ),
      moodiaryRoute(
        path: AboutRoute.path,
        builder: (_, _) => const _AboutSettings(),
      ),
      moodiaryRoute(
        path: DesktopSettingsView.privacy,
        builder: (_, _) => DesktopPrivacySettings(
          biometricsSupported: widget.biometricsSupported,
        ),
      ),
      moodiaryRoute(
        path: DiarySettingRoute.path,
        builder: (_, _) => const DiarySettingPage(),
      ),
      moodiaryRoute(
        path: StorageRoute.path,
        builder: (_, _) => const StoragePage(),
      ),
      moodiaryRoute(
        path: LicensesRoute.path,
        builder: (_, state) => LicenseListPage.fromRoute(state),
      ),
      moodiaryRoute(
        path: AccentRoute.path,
        builder: (_, _) => const AccentPage(),
      ),
      moodiaryRoute(path: FontRoute.path, builder: (_, _) => const FontPage()),
      moodiaryRoute(
        path: ServicesRoute.path,
        builder: (_, _) => const ServicesPage(),
      ),
      ...editorRoutes(),
      ...syncRoutes(),
      ...exportRoutes(),
      ...assistantRoutes(),
      ...mcpRoutes(),
      ...reminderRoutes(),
      ...mediaRoutes(),
      ...diaryRoutes(),
    ],
  );

  String _categoryFor(String path) {
    if (path == AccentRoute.path || path == FontRoute.path) {
      return DesktopSettingsView.appearance;
    }
    if (path == EditorToolbarSettingRoute.path) {
      return DiarySettingRoute.path;
    }
    if (path == LanReceiveRoute.path ||
        path == LanSendRoute.path ||
        path == SyncLogRoute.path) {
      return BackupSyncRoute.path;
    }
    if (path == ImportMarkdownRoute.path || path == ExportFormatRoute.path) {
      return ExportRoute.path;
    }
    if (path == LicensesRoute.path) {
      return AboutRoute.path;
    }
    return path;
  }

  @override
  void didUpdateWidget(DesktopSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request != null && oldWidget.request != widget.request) {
      _activePath = widget.request!.path;
      router.go(_activePath);
    }
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.theme.colors;
    final selectedCategory = _categoryFor(_activePath);
    final categories = <String, String>{
      DesktopSettingsView.appearance: t.desktop.settingsAppearance,
      DiarySettingRoute.path: t.desktop.settingsDiaryAndEditor,
      ReminderRoute.path: t.reminder.title,
      DesktopSettingsView.privacy: t.desktop.settingsPrivacyAndLock,
      AssistantSettingRoute.path: t.app.servicesAssistant,
      McpRoute.path: t.app.mcpPageTitle,
      ServicesRoute.path: t.app.services,
      BackupSyncRoute.path: t.desktop.settingsSyncAndBackup,
      ExportRoute.path: t.export.pageTitle,
      StorageRoute.path: t.storage.title,
      AboutRoute.path: t.app.about,
    };

    return ColoredBox(
      color: colors.background,
      child: Row(
        children: [
          SizedBox(
            width: 200,
            child: ColoredBox(
              color: colors.fillSubtle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 40,
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsetsDirectional.only(start: 18),
                    child: Text(
                      t.app.settingsTitle,
                      style:
                          context.theme.typography.bodyMedium.emphasized.text,
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      primary: false,
                      padding: const EdgeInsets.all(8),
                      children: [
                        for (final entry in categories.entries) ...[
                          _SettingsCategoryRow(
                            label: entry.value,
                            selected: entry.key == selectedCategory,
                            onTap: () {
                              setState(() => _activePath = entry.key);
                              router.go(entry.key);
                            },
                          ),
                          const SizedBox(height: 4),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const MDivider.vertical(),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                HeroControllerScope.none(
                  child: Router(
                    routeInformationProvider: router.routeInformationProvider,
                    routeInformationParser: router.routeInformationParser,
                    routerDelegate: router.routerDelegate,
                  ),
                ),
                PositionedDirectional(
                  top: 6,
                  end: 8,
                  child: MIconButton(
                    diameter: 28,
                    icon: const Icon(LucideIcons.x, size: 16),
                    tooltip: t.common.close,
                    shortcut: const SingleActivator(LogicalKeyboardKey.escape),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCategoryRow extends StatelessWidget {
  const _SettingsCategoryRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final radius = BorderRadius.circular(MuiRadius.forHeight(32));

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: MInkWell(
        borderRadius: radius,
        backgroundColor: selected ? colors.selected : null,
        hoverColor: selected ? colors.selected : colors.fill,
        pressedColor: selected ? colors.selected : colors.fillHover,
        onTap: onTap,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: selected
                    ? typography.bodyMedium.emphasized.withColor(
                        colors.onSelected,
                      )
                    : typography.bodyMedium.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopSettingsPage extends StatelessWidget {
  const _DesktopSettingsPage({
    required this.title,
    this.subtitle,
    required this.slivers,
  });

  final String title;
  final String? subtitle;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final typography = theme.typography;
    final spacing = theme.spacing;
    return ColoredBox(
      color: theme.colors.background,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: spacing.lg,
              vertical: spacing.xl,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: typography.titleLarge.emphasized.text,
                        ),
                        if (subtitle case final detail?) ...[
                          const SizedBox(height: 4),
                          Text(detail, style: typography.bodyMedium.textMuted),
                        ],
                      ],
                    ),
                  ),
                ),
                const SliverGap(8),
                ...slivers,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceSettings extends ConsumerWidget {
  const _AppearanceSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.l10n;
    final colors = context.theme.colors;
    final mode = ref.watch(
      appSettingsControllerProvider.select((s) => s.themeMode),
    );
    return _DesktopSettingsPage(
      title: t.desktop.settingsAppearance,
      subtitle: t.desktop.settingsAppearanceSubtitle,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: t.app.sectionDisplay,
          children: [
            MListTile.select<MThemeMode>(
              title: t.app.themeMode,
              value: mode,
              options: [
                MSelectOption(value: .system, label: t.app.themeModeSystem),
                MSelectOption(value: .light, label: t.app.themeModeLight),
                MSelectOption(value: .dark, label: t.app.themeModeDark),
              ],
              onChanged: ref
                  .read(appSettingsControllerProvider.notifier)
                  .setThemeMode,
            ),
            MListTile(
              title: t.app.accentTitle,
              subtitle: watchAccent(ref).label(context),
              trailing: Icon(LucideIcons.chevronRight, color: colors.textMuted),
              onTap: () => const AccentRoute().push(context),
            ),
            MListTile(
              title: t.app.fontStyle,
              trailing: Icon(LucideIcons.chevronRight, color: colors.textMuted),
              onTap: () => const FontRoute().push(context),
            ),
          ],
        ),
      ],
    );
  }
}

class DesktopPrivacySettings extends ConsumerStatefulWidget {
  const DesktopPrivacySettings({super.key, this.biometricsSupported});

  final bool? biometricsSupported;

  @override
  ConsumerState<DesktopPrivacySettings> createState() =>
      _DesktopPrivacySettingsState();
}

class _DesktopPrivacySettingsState
    extends ConsumerState<DesktopPrivacySettings> {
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
      builder: (_) => _DesktopVerifyPinSheet(action: action),
    );
    return ok ?? false;
  }

  Future<void> _toggleLock(bool value) async {
    if (_lockBusy) return;
    setState(() => _lockBusy = true);
    try {
      if (value) {
        await MSheet.show<void>(
          context,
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
      if (mounted) setState(() => _lockBusy = false);
    }
  }

  Future<void> _changePassword() async {
    if (!await _verifyCurrentPin(.passcodeChange)) return;
    if (!mounted) return;
    await MSheet.show<void>(
      context,
      builder: (_) => const _DesktopSetPinSheet(change: true),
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
      if (!await _verifyCurrentPin(.biometricEnable)) return;
      if (await AppAuth.biometric()) {
        MoodiaryKVs.supportBiometrics.set(true);
      }
    } finally {
      if (mounted) setState(() => _biometricBusy = false);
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

    return _DesktopSettingsPage(
      title: t.desktop.settingsPrivacyAndLock,
      subtitle: t.desktop.settingsPrivacySubtitle,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: t.desktop.lockSectionAppLock,
          children: [
            MListTile.switchTile(
              title: t.desktop.lockEnableTitle,
              subtitle: t.desktop.lockEnableSubtitle,
              value: lockEnabled,
              busy: _lockBusy,
              onChanged: _toggleLock,
            ),
            if (lockEnabled) ...[
              MListTile(
                title: t.desktop.lockChangePassword,
                subtitle: t.desktop.lockPinSubtitle,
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
                  subtitle: mac
                      ? t.desktop.lockTouchIdSubtitle
                      : t.desktop.lockWindowsHelloSubtitle,
                  value: bioEnabled,
                  busy: _biometricBusy,
                  onChanged: _toggleBiometric,
                ),
            ],
          ],
        ),
        MSliverSettingGroup(
          title: t.desktop.lockSectionAutoLock,
          children: [
            MListTile.select<int>(
              title: t.desktop.idleLock,
              subtitle: t.desktop.idleLockSubtitle,
              value: idleMinutes,
              options: [
                for (final n in _kIdleLockMinuteOptions)
                  MSelectOption(
                    value: n,
                    label: t.desktop.minutes(count: n),
                  ),
              ],
              onChanged: MoodiaryKVs.desktopLockMinutes.set,
            ),
            MListTile.switchTile(
              title: t.desktop.lockOnSleepTitle,
              subtitle: t.desktop.lockOnSleepSubtitle,
              value: lockOnSleep,
              onChanged: MoodiaryKVs.desktopLockOnSleep.set,
            ),
          ],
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
      subtitle: prompt,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: MPinField(
            length: MPinField.defaultLength,
            controller: _pin,
            obscureText: true,
            autofocus: true,
            enabled: !_saving,
            errorText: _error,
            semanticLabel: prompt,
            onCompleted: _onCompleted,
          ),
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
      if (remaining == Duration.zero) timer.cancel();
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
      title: widget.action.title,
      subtitle: context.l10n.lock.authSubtitle,
      icon: widget.action.icon,
      isDestructive: widget.action.destructive,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: MPinField(
            length: MPinField.defaultLength,
            controller: _pin,
            obscureText: true,
            autofocus: true,
            enabled: !_verifying && !_lockedOut,
            errorText: _error,
            semanticLabel: context.l10n.lock.prompt,
            onCompleted: _onCompleted,
          ),
        ),
      ),
    );
  }
}

class _AboutSettings extends StatelessWidget {
  const _AboutSettings();

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final colors = context.theme.colors;
    final version = MoodiaryKVs.appVersion.get() ?? '';
    return _DesktopSettingsPage(
      title: t.app.about,
      subtitle: version.isNotEmpty
          ? '${t.common.appName} $version'
          : t.common.appName,
      slivers: [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: MoodiaryLogo(size: 56),
              ),
            ),
          ),
        ),
        MSliverSettingGroup(
          children: [
            MListTile(
              title: t.app.aboutSource,
              trailing: Icon(LucideIcons.externalLink, color: colors.textMuted),
              onTap: () =>
                  launchUrl(Uri.parse('https://github.com/ZhuJHua/moodiary')),
            ),
            MListTile(
              title: t.app.aboutLicenses,
              trailing: Icon(LucideIcons.chevronRight, color: colors.textMuted),
              onTap: () => LicensesRoute(version: version).push(context),
            ),
          ],
        ),
      ],
    );
  }
}
