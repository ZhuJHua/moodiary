import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/cloud_key_service.dart';
import '../../application/re_cipher.dart';

Future<String?> promptLocalPassword(
  BuildContext context, {
  bool change = false,
}) {
  final fields = GlobalKey<_PasswordFieldsState>();
  return MSheet.show<String>(
    context,
    builder: (context) {
      void save() {
        final password = fields.currentState!.validate();
        if (password != null) Navigator.of(context).pop(password);
      }

      return MSheetScaffold<String>(
        icon: LucideIcons.keyRound,
        title: change
            ? context.l10n.sync.keyChangeTitle
            : context.l10n.sync.keySetTitle,
        subtitle: change
            ? context.l10n.sync.keyChangeSubtitle
            : context.l10n.sync.keySetSubtitle,
        actions: [
          MAction(label: context.l10n.common.cancel, role: .cancel),
          MAction(
            label: context.l10n.common.save,
            role: .confirm,
            isPrimary: true,
            onPressed: save,
          ),
        ],
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          spacing: 14,
          children: [
            _PasswordFields(key: fields, onSubmitted: save),
            if (change) MCallout(message: context.l10n.sync.cloudPassword),
          ],
        ),
      );
    },
  );
}

typedef CloudResetChoice = ({ResetKey key, String? password});

Future<CloudResetChoice?> promptCloudReset(
  BuildContext context, {
  required bool hasDek,
  required bool keepNeedsPassword,
  required bool warnRotation,
}) {
  final choices = resetKeys(hasDek: hasDek);
  var selected = choices.first;
  final fields = GlobalKey<_PasswordFieldsState>();
  return MSheet.show<CloudResetChoice>(
    context,
    builder: (_) => StatefulBuilder(
      builder: (context, setState) {
        final needsPassword =
            requirementsFor(
              .reset,
              hasDek: hasDek,
              resetKey: selected,
              needsPassword: keepNeedsPassword,
            ).password ==
            .newPassword;
        return MSheetScaffold<CloudResetChoice>(
          isDestructive: true,
          icon: LucideIcons.rotateCcw,
          title: context.l10n.sync.keyResetTitle,
          subtitle: context.l10n.sync.keyResetMessage,
          actions: [
            MAction(label: context.l10n.common.cancel, role: .cancel),
            MAction(
              label: context.l10n.sync.keyResetConfirm,
              role: .confirm,
              isDestructive: true,
              onPressed: () {
                final password = needsPassword
                    ? fields.currentState!.validate()
                    : null;
                if (needsPassword && password == null) return;
                Navigator.of(context).pop((key: selected, password: password));
              },
            ),
          ],
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 14,
            children: [
              RadioGroup<ResetKey>(
                groupValue: selected,
                onChanged: (key) {
                  if (key != null) setState(() => selected = key);
                },
                child: MListGroup(
                  children: [
                    for (final key in choices)
                      MListTile.radio<ResetKey>(
                        value: key,
                        title: switch (key) {
                          .keep => context.l10n.sync.cloudLocal,
                          .rotate => context.l10n.sync.cloudRotate,
                          .plain => context.l10n.sync.cloudResetPlain,
                        },
                        subtitleWidget: Text(switch (key) {
                          .keep => context.l10n.sync.cloudLocalHint,
                          .rotate => context.l10n.sync.cloudRotateHint,
                          .plain => context.l10n.sync.cloudResetPlainHint,
                        }),
                      ),
                  ],
                ),
              ),
              if (needsPassword) _PasswordFields(key: fields),
              if (selected == .rotate && warnRotation)
                MCallout(
                  level: .warning,
                  message: context.l10n.sync.cloudRotateWarning,
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _PasswordFields extends StatefulWidget {
  const _PasswordFields({super.key, this.onSubmitted});

  final VoidCallback? onSubmitted;

  @override
  State<_PasswordFields> createState() => _PasswordFieldsState();
}

class _PasswordFieldsState extends State<_PasswordFields> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _empty = false;
  bool _mismatch = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? validate() {
    final password = _password.text.trim();
    setState(() {
      _empty = password.isEmpty;
      _mismatch = !_empty && password != _confirm.text.trim();
    });
    return _empty || _mismatch ? null : password;
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    spacing: 14,
    children: [
      MField(
        controller: _password,
        label: context.l10n.sync.keyNew,
        obscureText: true,
        textInputAction: .next,
        errorText: _empty ? context.l10n.sync.keyNeedPassword : null,
      ),
      MField(
        controller: _confirm,
        label: context.l10n.sync.keyConfirm,
        obscureText: true,
        onSubmitted: (_) => widget.onSubmitted?.call(),
        errorText: _mismatch ? context.l10n.sync.keyMismatch : null,
      ),
    ],
  );
}

Future<T?> showKeyProgress<T>(
  BuildContext context, {
  required String title,
  required Future<T> Function(ReCipherProgress onProgress) start,
  void Function()? onPause,
}) async {
  Future<T>? work;
  late final MProgressHandle<void> handle;
  handle = MAlert.progress(
    context,
    title: title,
    pauseLabel: onPause == null ? null : l10n.sync.cloudPause,
    onPause: onPause,
    label: '0 / ? · ${l10n.sync.keyPreparing}',
    onShown: () {
      work = Future.sync(
        () => start(
          (done, total, label) => handle.update(
            value: total == 0 ? null : done / total,
            label: '$done / ${total == 0 ? '?' : total} · $label',
          ),
        ),
      );
      unawaited(
        work!.then<void>(
          (_) => handle.close(),
          onError: (Object _) => handle.close(),
        ),
      );
    },
  );
  await handle.result;
  return work;
}
