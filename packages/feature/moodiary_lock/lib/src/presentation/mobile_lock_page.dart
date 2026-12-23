import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

@visibleForTesting
const Duration kLockClearDelay = Duration(milliseconds: 280);

class MobileLockPage extends StatefulWidget {
  final String? lockType;

  const MobileLockPage({super.key, this.lockType});

  factory MobileLockPage.fromRoute(GoRouterState state) =>
      MobileLockPage(lockType: state.params['lock_type'] as String?);

  @override
  State<MobileLockPage> createState() => _MobileLockPageState();
}

class _MobileLockPageState extends State<MobileLockPage> {
  bool _unlocked = false;

  void _unlock() {
    setState(() => _unlocked = true);
    Future.delayed(kLockClearDelay, () {
      if (!mounted) return;
      if (widget.lockType == 'pause') {
        // An imperative pop bypasses PopScope(canPop: false).
        Navigator.of(context).pop();
      } else {
        const DiaryHomeRoute().go(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (widget.lockType != 'pause') {
          SystemNavigator.pop();
        }
      },
      child: MScaffold(
        appBar: const MAppBar(automaticallyImplyLeading: false),
        extendBodyBehindAppBar: true,
        body: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: .min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _unlocked
                      ? Icon(
                          LucideIcons.lockOpen,
                          key: const ValueKey('unlock'),
                          size: 28,
                          color: scheme.accentText,
                        )
                      : Icon(
                          LucideIcons.lock,
                          key: const ValueKey('lock'),
                          size: 28,
                          color: scheme.text,
                        ),
                ),
                const SizedBox(height: 24),
                PasscodeGate(
                  title: context.l10n.lock.prompt,
                  onVerified: _unlock,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
