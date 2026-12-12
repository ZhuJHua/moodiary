import 'package:mui/mui.dart';

final rootNavigator = GlobalKey<NavigatorState>();

/// The last thing a specimen reported, shown above the current page.
final lastEvent = ValueNotifier('');
void say(Object? event) => lastEvent.value = '$event';

class DemoSettings {
  const DemoSettings({
    this.brightness,
    this.accent = MuiAccent.gray,
    this.density,
    this.textScale = 1,
    this.highContrast = false,
    this.hapticsEnabled = true,
    this.textDirection = TextDirection.ltr,
  });

  /// Null follows the system.
  final Brightness? brightness;
  final MuiAccent accent;

  /// Null follows the input device.
  final MuiDensity? density;
  final double textScale;
  final bool highContrast;
  final bool hapticsEnabled;
  final TextDirection textDirection;
}

final settings = ValueNotifier(const DemoSettings());

class DemoPage extends StatelessWidget {
  const DemoPage({super.key, required this.sections});
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    final inset = MWindowClass.of(context) == MWindowClass.compact
        ? 16.0
        : 32.0;
    final theme = context.theme;
    final window = MWindowClass.of(context).name;
    final pointer = MInputScope.pointerKindOf(context).name;
    final focusRing = MInputScope.focusVisibleOf(context);
    final dir = Directionality.of(context).name.toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(inset, 8, inset, 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              MTag(label: 'window: $window'),
              MTag(label: 'density: ${theme.density.mode.name}'),
              MTag(label: 'input: $pointer'),
              MTag(
                label: 'focusRing: ${focusRing ? 'on' : 'off'}',
                tone: focusRing ? MTagTone.selected : MTagTone.neutral,
              ),
              MTag(label: dir),
              if (settings.value.highContrast)
                const MTag(label: 'HC', tone: MTagTone.selected),
            ],
          ),
        ),
        ValueListenableBuilder(
          valueListenable: lastEvent,
          builder: (context, event, _) => event.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: EdgeInsets.symmetric(horizontal: inset, vertical: 4),
                  child: Semantics(liveRegion: true, child: Text(event)),
                ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(
              inset,
              16,
              inset,
              48 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: sections.length,
            separatorBuilder: (_, _) => const SizedBox(height: 32),
            itemBuilder: (_, index) => Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 816),
                child: sections[index],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class Section extends StatelessWidget {
  const Section(this.title, {super.key, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Text(title, style: context.theme.typography.titleSmall.textMuted),
      ...children,
    ],
  );
}

class Specimens extends StatelessWidget {
  const Specimens(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
}

/// Opens something from a button and reports what it returned.
class Opener extends StatelessWidget {
  const Opener(this.label, this.open, {super.key});
  final String label;
  final Object? Function(BuildContext anchor) open;

  @override
  Widget build(BuildContext context) => Builder(
    builder: (context) => MButton(
      label: label,
      variant: MButtonVariant.tonal,
      onPressed: () async {
        final result = await Future.value(open(context));
        say('$label → $result');
      },
    ),
  );
}

/// A bordered stage for a full-window component.
class Stage extends StatelessWidget {
  const Stage({super.key, required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => MSurface.outlined(
    child: SizedBox(height: height, child: child),
  );
}
