import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class SetPasswordSheet extends ConsumerStatefulWidget {
  final bool change;

  const SetPasswordSheet({super.key, this.change = false});

  @override
  ConsumerState<SetPasswordSheet> createState() => _SetPasswordSheetState();
}

class _SetPasswordSheetState extends ConsumerState<SetPasswordSheet> {
  final _pad = LockPinPadController();
  final _pin = MPinFieldController();
  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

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
        _pad.reject();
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
      _pad.reject();
      _pin.reject();
    }
  }

  @override
  Widget build(BuildContext context) {
    final prompt = switch ((_first == null, widget.change)) {
      (true, false) => context.l10n.lock.setPassword,
      (true, true) => context.l10n.lock.enterNew,
      (false, false) => context.l10n.lock.confirmPassword,
      (false, true) => context.l10n.lock.confirmNew,
    };

    if (context.theme.density.mode != .pointer) {
      return MSheetScaffold<void>(
        icon: LucideIcons.lockKeyhole,
        title: context.l10n.lock.title,
        child: Padding(
          padding: const .symmetric(vertical: 8),
          child: LockPinPad(
            controller: _pad,
            autofocus: true,
            enabled: !_saving,
            title: prompt,
            error: _error,
            onCompleted: _onCompleted,
          ),
        ),
      );
    }
    return MSheetScaffold<void>(
      icon: LucideIcons.lockKeyhole,
      title: widget.change
          ? context.l10n.lock.changePasscodeShort
          : context.l10n.lock.enableTitle,
      subtitle: prompt,
      showCloseButton: true,
      actions: [MAction(label: context.l10n.common.cancel, role: .cancel)],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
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
    );
  }
}
