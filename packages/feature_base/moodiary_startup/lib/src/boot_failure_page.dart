import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'bootstrap.dart';

class BootFailurePage extends ConsumerStatefulWidget {
  final TransitionBuilder? builder;
  final MuiDensity density;
  final VoidCallback? onQuit;
  final Object error;

  final StackTrace stackTrace;

  const BootFailurePage({
    super.key,
    this.builder,
    this.onQuit,
    this.density = const MuiDensity.touch(),
    required this.error,
    required this.stackTrace,
  });

  @override
  ConsumerState<BootFailurePage> createState() => _BootFailurePageState();
}

class _BootFailurePageState extends ConsumerState<BootFailurePage> {
  bool _copied = false;

  bool _resetting = false;

  bool _resetArmed = false;

  bool _resetDone = false;

  Object? _resetError;

  String? get _logPath {
    try {
      return AppFiles.getErrorLogPath();
    } catch (_) {
      return null;
    }
  }

  String get _details => 'Error: ${widget.error}\n\n${widget.stackTrace}';

  Future<void> _copy(String? logPath) async {
    final text = logPath == null ? _details : '$_details\n\n日志 / Log: $logPath';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copied = true);
  }

  Future<void> _reset() async {
    if (!_resetArmed) {
      setState(() => _resetArmed = true);
      return;
    }
    if (_resetting) return;
    setState(() => _resetting = true);
    try {
      await ref.read(resetDataActionProvider)();
      if (mounted) setState(() => _resetDone = true);
    } catch (e) {
      if (mounted) setState(() => _resetError = e);
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final logPath = _logPath;
    final theme = buildMuiTheme(brightness: .light, density: widget.density);
    return MuiApp(
      theme: theme,
      builder: widget.builder,
      debugShowCheckedModeBanner: false,
      home: MScaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _resetDone
                ? Center(
                    child: Column(
                      mainAxisSize: .min,
                      children: [
                        const Text(
                          '数据已清空。\n请关闭并重新打开应用。\n\n'
                          'Data cleared.\nPlease close and reopen the app.',
                          textAlign: TextAlign.center,
                        ),
                        if (widget.onQuit case final quit?) ...[
                          const SizedBox(height: 16),
                          MButton(
                            label: l10n.editor.migrationExit,
                            onPressed: quit,
                          ),
                        ],
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '启动失败 / Failed to start',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '应用在初始化时遇到错误。你的数据仍在设备上，可先重启应用重试。\n'
                        'The app hit an error during startup. Your data is still '
                        'on this device; restarting the app may help.',
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0x33888888)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              _details,
                              style: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (logPath != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          '日志 / Log: $logPath',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 16),
                      MButton(
                        label: _copied ? '已复制 / Copied' : '复制错误信息 / Copy error',
                        onPressed: () => _copy(logPath),
                      ),
                      const SizedBox(height: 8),
                      MButton(
                        variant: .danger,
                        label: _resetError != null
                            ? '清空失败 / Reset failed: $_resetError'
                            : _resetArmed
                            ? '再点一次确认清空所有数据 / Tap again to confirm'
                            : '清空所有数据（不可恢复） / Erase all data',
                        onPressed: _resetting ? null : _reset,
                      ),
                      if (widget.onQuit case final quit?) ...[
                        const SizedBox(height: 8),
                        MButton(
                          label: l10n.editor.migrationExit,
                          onPressed: _resetting ? null : quit,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
