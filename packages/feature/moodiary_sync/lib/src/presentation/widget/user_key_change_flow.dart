import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../application/re_cipher.dart';

Future<String?> promptLocalPassword(
  BuildContext context, {
  bool change = false,
}) => MAlert.prompt(
  context,
  title: change ? context.l10n.sync.keyNew : context.l10n.sync.cloudWrap,
  message: change ? context.l10n.sync.cloudPassword : null,
  obscureText: true,
  validator: (v) => v.isEmpty ? l10n.sync.keyNeedPassword : null,
);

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
