import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:mui/mui.dart';

import '../window/window_bar.dart';
import 'data_location.dart';

class DesktopBootFailurePage extends ConsumerStatefulWidget {
  const DesktopBootFailurePage({
    super.key,
    required this.error,
    required this.stackTrace,
    required this.onQuit,
  });
  final Object error;
  final StackTrace stackTrace;
  final VoidCallback onQuit;

  @override
  ConsumerState<DesktopBootFailurePage> createState() =>
      _DesktopBootFailurePageState();
}

class _DesktopBootFailurePageState
    extends ConsumerState<DesktopBootFailurePage> {
  final timestamp = DateTime.now().toString().split('.').first;
  bool busy = false, done = false, copied = false;
  String? failure;

  String? get logPath {
    try {
      return AppFiles.getErrorLogPath();
    } catch (_) {
      return null;
    }
  }

  Future<void> reset(BuildContext anchor) async {
    final t = anchor.l10n.desktop;
    if (!await MAlert.confirm(
          anchor,
          title: t.erase,
          message: t.eraseWarning,
          confirmLabel: t.erase,
          isDestructive: true,
          acknowledgeLabel: t.acknowledge,
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      busy = true;
      failure = null;
    });
    try {
      await ref.read(resetDataActionProvider)();
      if (mounted) setState(() => done = true);
    } catch (e) {
      if (mounted) setState(() => failure = t.eraseFailed(error: '$e'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MuiApp(
    theme: buildMuiTheme(
      brightness: MediaQuery.platformBrightnessOf(context),
      density: const MuiDensity.pointer(),
    ),
    debugShowCheckedModeBanner: false,
    locale: TranslationProvider.of(context).flutterLocale,
    supportedLocales: AppLocaleUtils.supportedLocales,
    home: WindowFrame(showDivider: false, child: Builder(builder: _body)),
  );

  Widget _body(BuildContext context) {
    final t = context.l10n;
    final d = t.desktop;
    final theme = context.theme;
    final type = theme.typography;
    final c = theme.colors;
    final path = logPath;
    final details = 'Error: ${widget.error}\n\n${widget.stackTrace}';
    final quit = MButton(
      variant: .tonal,
      label: t.editor.migrationExit,
      onPressed: busy ? null : widget.onQuit,
    );
    return ColoredBox(
      color: c.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              crossAxisAlignment: .stretch,
              spacing: 20,
              children: [
                if (done) ...[
                  Text(
                    d.erased,
                    textAlign: .center,
                    style: type.titleMedium.text,
                  ),
                  Center(child: quit),
                ] else ...[
                  Row(
                    spacing: 14,
                    crossAxisAlignment: .start,
                    children: [
                      Icon(
                        LucideIcons.circleAlert,
                        size: 32,
                        color: c.danger.text,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          spacing: 4,
                          children: [
                            Wrap(
                              spacing: 10,
                              crossAxisAlignment: .center,
                              children: [
                                Text(
                                  d.bootTitle,
                                  style: type.titleLarge.emphasized.text,
                                ),
                                if (d.bootTitle != d.bootEnglish)
                                  Text(
                                    d.bootEnglish,
                                    style: type.bodyMedium.textMuted,
                                  ),
                              ],
                            ),
                            Text(
                              d.bootMessage,
                              style: type.bodyMedium.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  MSurface(
                    color: c.fillSubtle,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      spacing: 10,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                d.logSummary,
                                style: type.bodySmall.emphasized.textMuted,
                              ),
                            ),
                            Text(
                              timestamp,
                              style: type.bodySmall.textMuted.tabular,
                            ),
                          ],
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: SingleChildScrollView(
                            primary: false,
                            child: Text(
                              details,
                              style: type.bodySmall.text.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                        if (path != null) ...[
                          const MListDivider(),
                          DataLocation(
                            directory: File(path).parent.path,
                            label: d.logPath(path: path),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Wrap(
                    alignment: .spaceBetween,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      MButton(
                        label: '${d.erase}…',
                        variant: .danger,
                        busy: busy,
                        onPressed: busy ? null : () => reset(context),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          quit,
                          MButton(
                            label: copied ? t.common.copied : d.copyError,
                            icon: const Icon(LucideIcons.copy, size: 16),
                            onPressed: () async {
                              try {
                                await Clipboard.setData(
                                  ClipboardData(
                                    text: path == null
                                        ? details
                                        : '$details\n\n${d.logPath(path: path)}',
                                  ),
                                );
                                if (mounted) setState(() => copied = true);
                              } catch (e) {
                                if (mounted) {
                                  setState(() => failure = e.toString());
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (failure case final error?)
                    MCallout(level: .error, message: error),
                  Text(d.eraseHint, style: type.bodySmall.textMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
