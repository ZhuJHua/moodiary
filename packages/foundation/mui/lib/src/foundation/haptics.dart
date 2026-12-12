import 'dart:async' show FutureOr, unawaited;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart'
    show HapticFeedback, MissingPluginException, PlatformException;
import 'package:flutter/widgets.dart';
import 'package:mhaptics/mhaptics.dart';
import 'package:mui/src/foundation/input_mode.dart';

/// Semantic tactile feedback aligned with Apple HIG (`UIFeedbackGenerator`)
/// and Android LRA haptics (`HapticFeedbackConstants` / primitives).
enum MHapticType {
  /// Discrete selection change (date cell, swatch, segment, chip, tab).
  selection,

  /// High-frequency mechanical detent (time wheel step, slider division tick).
  tick,

  /// Switch or toggle transitioned to the ON state.
  toggleOn,

  /// Switch or toggle transitioned to the OFF state.
  toggleOff,

  /// Light physical impact or gesture threshold (pull-to-refresh armed, remove).
  light,

  /// Medium physical impact (slider boundary collision, drag lift).
  medium,

  /// Heavy physical impact (high-stakes destructive confirmation).
  heavy,

  /// Cushioned, low-frequency impact.
  soft,

  /// Crisp, sharp mechanical impact.
  rigid,

  /// Task completed successfully.
  success,

  /// Cautionary warning feedback.
  warning,

  /// Action rejected or task failed.
  error,
}

/// Platform driver invoked by [MHaptics] to play a semantic [MHapticType].
typedef MHapticsDriver = FutureOr<void> Function(MHapticType type);

final _nativeHapticsApi = HapticsApi();

NativeHapticType _toNativeHapticType(MHapticType type) => switch (type) {
  MHapticType.selection => NativeHapticType.selection,
  MHapticType.tick => NativeHapticType.tick,
  MHapticType.toggleOn => NativeHapticType.toggleOn,
  MHapticType.toggleOff => NativeHapticType.toggleOff,
  MHapticType.light => NativeHapticType.light,
  MHapticType.medium => NativeHapticType.medium,
  MHapticType.heavy => NativeHapticType.heavy,
  MHapticType.soft => NativeHapticType.soft,
  MHapticType.rigid => NativeHapticType.rigid,
  MHapticType.success => NativeHapticType.success,
  MHapticType.warning => NativeHapticType.warning,
  MHapticType.error => NativeHapticType.error,
};

/// Pure Flutter [MHapticsDriver] backed by [HapticFeedback].
Future<void> flutterHapticsDriver(MHapticType type) => switch (type) {
  MHapticType.selection ||
  MHapticType.tick ||
  MHapticType.toggleOff => HapticFeedback.selectionClick(),
  MHapticType.toggleOn ||
  MHapticType.light ||
  MHapticType.soft => HapticFeedback.lightImpact(),
  MHapticType.medium || MHapticType.rigid => HapticFeedback.mediumImpact(),
  MHapticType.heavy => HapticFeedback.heavyImpact(),
  MHapticType.success => HapticFeedback.successNotification(),
  MHapticType.warning => HapticFeedback.warningNotification(),
  MHapticType.error => HapticFeedback.errorNotification(),
};

/// Default [MHapticsDriver] backed by `mhaptics` (Android 3-tier LRA and
/// iOS Taptic Engine), falling back to [flutterHapticsDriver] when the native
/// Pigeon channel is absent.
Future<void> defaultMuiHapticsDriver(MHapticType type) async {
  try {
    await _nativeHapticsApi.trigger(_toNativeHapticType(type));
  } on MissingPluginException {
    await flutterHapticsDriver(type);
  } on PlatformException catch (e) {
    if (e.code == 'channel-error') {
      await flutterHapticsDriver(type);
      return;
    }
    rethrow;
  }
}

/// Configures haptic feedback availability and driver for its subtree.
///
/// Omitted fields inherit from the nearest enclosing [MHapticsScope],
/// defaulting to enabled with [defaultMuiHapticsDriver].
class MHapticsScope extends StatelessWidget {
  const MHapticsScope({
    super.key,
    this.enabled,
    this.driver,
    required this.child,
  });

  final bool? enabled;
  final MHapticsDriver? driver;
  final Widget child;

  /// Subscribes [context] to whether haptics are enabled in the nearest scope.
  static bool isEnabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MHapticsData>()?.enabled ??
      true;

  /// Reads whether haptics are enabled without registering a rebuild dependency.
  static bool readEnabled(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MHapticsData>()?.enabled ?? true;

  /// Reads the active [MHapticsDriver] without registering a rebuild dependency.
  static MHapticsDriver readDriver(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MHapticsData>()?.driver ??
      defaultMuiHapticsDriver;

  @override
  Widget build(BuildContext context) {
    final parent = context.dependOnInheritedWidgetOfExactType<_MHapticsData>();
    return _MHapticsData(
      enabled: enabled ?? parent?.enabled ?? true,
      driver: driver ?? parent?.driver ?? defaultMuiHapticsDriver,
      child: child,
    );
  }
}

class _MHapticsData extends InheritedWidget {
  const _MHapticsData({
    required this.enabled,
    required this.driver,
    required super.child,
  });

  final bool enabled;
  final MHapticsDriver driver;

  @override
  bool updateShouldNotify(_MHapticsData oldWidget) =>
      enabled != oldWidget.enabled || driver != oldWidget.driver;
}

bool _isDesktopOrWeb() =>
    kIsWeb ||
    switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };

/// Entry point for triggering semantic tactile feedback in `mui` and apps.
///
/// Automatically respects [MHapticsScope.readEnabled], stays silent on desktop
/// and web platforms, and suppresses playback when live pointer input is mouse.
abstract final class MHaptics {
  static void trigger(BuildContext context, MHapticType type) {
    if (!MHapticsScope.readEnabled(context)) return;
    if (_isDesktopOrWeb()) return;
    if (MInputScope.readPointerKind(context) == MPointerKind.mouse) return;
    final driver = MHapticsScope.readDriver(context);
    try {
      final result = driver(type);
      if (result is Future<void>) {
        unawaited(
          result.catchError(
            (Object _, StackTrace _) {},
            test: (error) =>
                error is PlatformException || error is MissingPluginException,
          ),
        );
      }
    } on PlatformException {
      // Native haptics are best-effort; never interrupt user gestures.
    } on MissingPluginException {
      // Unregistered channel on unsupported platform or isolated test.
    }
  }

  static void selection(BuildContext context) =>
      trigger(context, MHapticType.selection);

  static void tick(BuildContext context) => trigger(context, MHapticType.tick);

  static void toggle(BuildContext context, bool value) =>
      trigger(context, value ? MHapticType.toggleOn : MHapticType.toggleOff);

  static void light(BuildContext context) =>
      trigger(context, MHapticType.light);

  static void medium(BuildContext context) =>
      trigger(context, MHapticType.medium);

  static void heavy(BuildContext context) =>
      trigger(context, MHapticType.heavy);

  static void soft(BuildContext context) => trigger(context, MHapticType.soft);

  static void rigid(BuildContext context) =>
      trigger(context, MHapticType.rigid);

  static void success(BuildContext context) =>
      trigger(context, MHapticType.success);

  static void warning(BuildContext context) =>
      trigger(context, MHapticType.warning);

  static void error(BuildContext context) =>
      trigger(context, MHapticType.error);
}
