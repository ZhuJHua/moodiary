import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

const List<Color> kColorSwatches = [
  Color(0xFF0A0A0A),
  Color(0xFF525252),
  Color(0xFFA3A3A3),
  Color(0xFFA72126),
  Color(0xFFC2703A),
  Color(0xFFECD452),
  Color(0xFF4F794A),
  Color(0xFF2E59A7),
  Color(0xFF45465E),
];

/// Radix step 9 swatches. Gray has its own neutral accent.
const List<Color> kAccentSwatches = [
  Color(0xFFE5484D),
  Color(0xFFF76B15),
  Color(0xFFFFC53D),
  Color(0xFF30A46C),
  Color(0xFF12A594),
  Color(0xFF0090FF),
  Color(0xFF3E63DD),
  Color(0xFF6E56CF),
];

abstract final class MColorPicker {
  static Future<Color?> show(
    BuildContext context, {
    required Color initialColor,
  }) async {
    final draft = _ColorDraft(initialColor);
    final confirmed = await MAlert.show<bool>(
      context,
      title: context.muiL10n.colorPickerTitle,
      content: _ColorPickerContent(draft: draft),
      actions: [
        MAction(label: context.muiL10n.cancel, value: false),
        MAction(label: context.muiL10n.ok, value: true, isPrimary: true),
      ],
    );
    return confirmed == true ? draft.color : null;
  }
}

class _ColorDraft {
  HSVColor hsv;

  _ColorDraft(Color initial) : hsv = HSVColor.fromColor(initial);

  Color get color => hsv.toColor();
}

enum _InputMode {
  hex,
  rgb,
  hsv,
  hsl;

  _InputMode get next =>
      _InputMode.values[(index + 1) % _InputMode.values.length];
}

class _ColorPickerContent extends StatefulWidget {
  final _ColorDraft draft;

  const _ColorPickerContent({required this.draft});

  @override
  State<_ColorPickerContent> createState() => _ColorPickerContentState();
}

class _ColorPickerContentState extends State<_ColorPickerContent> {
  _InputMode _mode = .hex;

  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};

  HSVColor get _hsv => widget.draft.hsv;

  @override
  void initState() {
    super.initState();
    for (final key in const ['hex', 'a', 'b', 'c']) {
      _controllers[key] = TextEditingController();
      _focusNodes[key] = FocusNode();
    }
    _syncFields();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncFields() {
    void put(String key, String value) {
      if (_focusNodes[key]!.hasFocus) return;
      final controller = _controllers[key]!;
      if (controller.text == value) return;
      controller.text = value;
    }

    final color = widget.draft.color;
    switch (_mode) {
      case .hex:
        put('hex', hexOfColor(color).substring(1));
      case .rgb:
        put('a', '${_byteOf(color.r)}');
        put('b', '${_byteOf(color.g)}');
        put('c', '${_byteOf(color.b)}');
      case .hsv:
        put('a', '${_hsv.hue.round()}');
        put('b', '${(_hsv.saturation * 100).round()}');
        put('c', '${(_hsv.value * 100).round()}');
      case .hsl:
        final hsl = _hsvToHsl(_hsv);
        put('a', '${hsl.hue.round()}');
        put('b', '${(hsl.saturation * 100).round()}');
        put('c', '${(hsl.lightness * 100).round()}');
    }
  }

  void _commit(HSVColor next) {
    setState(() => widget.draft.hsv = next);
    _syncFields();
  }

  void _commitColor(Color color) {
    final parsed = HSVColor.fromColor(color);
    _commit(parsed.saturation == 0 ? parsed.withHue(_hsv.hue) : parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      mainAxisSize: .min,
      children: [
        _SaturationValuePanel(
          hsv: _hsv,
          onChanged: (saturation, value) =>
              _commit(_hsv.withSaturation(saturation).withValue(value)),
        ),
        const SizedBox(height: 13),
        _HueSlider(
          hue: _hsv.hue,
          onChanged: (hue) => _commit(_hsv.withHue(hue)),
        ),
        const SizedBox(height: 14),
        _buildFields(),
        if (context.theme.density.mode == MuiInputMode.pointer) ...[
          const SizedBox(height: 12),
          MSwatchRow(selected: widget.draft.color, onSelected: _commitColor),
        ],
      ],
    );
  }

  Widget _buildFields() {
    final rotate = _ModeButton(
      label: _mode.next.name.toUpperCase(),
      onTap: () => setState(() {
        _mode = _mode.next;
        _syncFields();
      }),
    );

    if (_mode == .hex) {
      return Row(
        spacing: 8,
        children: [
          Expanded(
            child: _PickerField(
              controller: _controllers['hex']!,
              focusNode: _focusNodes['hex']!,
              label: 'HEX',
              formatters: [
                const _UpperCaseFormatter(),
                FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-FxX#＃]')),
              ],
              maxLength: 6,
              onChanged: (text) {
                final parsed = parseHexColor(text);
                if (parsed != null) _commitColor(parsed);
              },
            ),
          ),
          rotate,
        ],
      );
    }

    final labels = switch (_mode) {
      .rgb => const ['R', 'G', 'B'],
      .hsv => const ['H', 'S', 'V'],
      _ => const ['H', 'S', 'L'],
    };
    return Row(
      spacing: 8,
      children: [
        for (final (index, key) in const ['a', 'b', 'c'].indexed)
          Expanded(
            child: _PickerField(
              controller: _controllers[key]!,
              focusNode: _focusNodes[key]!,
              label: labels[index],
              formatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 3,
              onChanged: (_) => _onNumbersChanged(),
            ),
          ),
        rotate,
      ],
    );
  }

  void _onNumbersChanged() {
    double read(String key, double max) =>
        ((double.tryParse(_controllers[key]!.text) ?? 0) / max).clamp(0.0, 1.0);

    if (_mode == .rgb) {
      int byte(String key) =>
          (int.tryParse(_controllers[key]!.text) ?? 0).clamp(0, 255);
      _commitColor(Color.fromARGB(255, byte('a'), byte('b'), byte('c')));
      return;
    }
    final hue = (double.tryParse(_controllers['a']!.text) ?? 0) % 360;
    final second = read('b', 100);
    final third = read('c', 100);
    _commit(
      _mode == .hsl
          ? _hslToHsv(HSLColor.fromAHSL(1, hue, second, third))
          : HSVColor.fromAHSV(1, hue, second, third),
    );
  }
}

class _SaturationValuePanel extends StatelessWidget {
  final HSVColor hsv;
  final void Function(double saturation, double value) onChanged;

  const _SaturationValuePanel({required this.hsv, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const height = 126.0;

        void handle(Offset local) => onChanged(
          (local.dx / width).clamp(0.0, 1.0),
          1 - (local.dy / height).clamp(0.0, 1.0),
        );

        return GestureDetector(
          onPanDown: (details) => handle(details.localPosition),
          onPanUpdate: (details) => handle(details.localPosition),
          child: ClipRRect(
            borderRadius: MuiRadius.md,
            child: SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [MColors.white, Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: .bottomCenter,
                          end: .topCenter,
                          colors: [MColors.black, Color(0x00000000)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: hsv.saturation * width - _kKnobSize / 2,
                    top: (1 - hsv.value) * height - _kKnobSize / 2,
                    child: _Knob(color: hsv.toColor()),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HueSlider extends StatelessWidget {
  final double hue;
  final ValueChanged<double> onChanged;

  const _HueSlider({required this.hue, required this.onChanged});

  static const List<Color> _spectrum = [
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        void handle(Offset local) =>
            onChanged(((local.dx / width).clamp(0.0, 1.0)) * 360);

        return GestureDetector(
          onPanDown: (details) => handle(details.localPosition),
          onPanUpdate: (details) => handle(details.localPosition),
          child: SizedBox(
            height: _kKnobSize,
            child: Stack(
              alignment: .centerLeft,
              children: [
                Container(
                  height: 13,
                  decoration: const BoxDecoration(
                    borderRadius: .all(.circular(7)),
                    gradient: LinearGradient(colors: _spectrum),
                  ),
                ),
                Positioned(
                  left: (hue / 360) * width - _kKnobSize / 2,
                  child: _Knob(
                    color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const double _kKnobSize = 20;

class _Knob extends StatelessWidget {
  final Color color;

  const _Knob({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _kKnobSize,
      height: _kKnobSize,
      decoration: BoxDecoration(
        color: color,
        shape: .circle,
        border: Border.all(color: MColors.white, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: MColors.black.withValues(alpha: 0.35),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }
}

class _PickerField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final List<TextInputFormatter> formatters;
  final int maxLength;
  final ValueChanged<String> onChanged;

  const _PickerField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.formatters,
    required this.maxLength,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MField(
      controller: controller,
      focusNode: focusNode,
      label: label,
      maxLength: maxLength,
      minHeight: context.theme.density.mode == MuiInputMode.pointer
          ? context.theme.density.fieldMin
          : 42,
      keyboardType: label == 'HEX' ? null : .number,
      textInputAction: .done,
      inputFormatters: formatters,
      onChanged: onChanged,
      onSubmitted: onChanged,
      showClear: false,
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ModeButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final density = context.theme.density;
    final height = density.mode == MuiInputMode.pointer
        ? density.fieldMin
        : 42.0;
    final radius = BorderRadius.circular(MuiRadius.forHeight(height));
    return Padding(
      padding: const .only(top: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.fillStronger,
          borderRadius: radius,
        ),
        child: MInkWell(
          borderRadius: radius,
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: height,
            child: Center(
              child: Text(
                label,
                style: context.theme.typography.labelSmall.emphasized.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  const _UpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    if (upper == newValue.text) return newValue;
    return TextEditingValue(
      text: upper,
      selection: newValue.selection,
      composing: .empty,
    );
  }
}

class MSwatchRow extends StatefulWidget {
  final List<Color> swatches;
  final Color selected;
  final ValueChanged<Color> onSelected;

  const MSwatchRow({
    super.key,
    this.swatches = kColorSwatches,
    required this.selected,
    required this.onSelected,
  });

  @override
  State<MSwatchRow> createState() => _MSwatchRowState();
}

class _MSwatchRowState extends State<MSwatchRow> {
  final _nodes = <FocusNode>[];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final swatches = widget.swatches;
    final selected = widget.selected;
    final density = context.theme.density;
    final pointer = density.mode == MuiInputMode.pointer;
    final maxSize = pointer ? density.controlMd : density.hitTarget;
    while (_nodes.length < swatches.length) {
      _nodes.add(FocusNode());
    }
    while (_nodes.length > swatches.length) {
      _nodes.removeLast().dispose();
    }
    final row = Row(
      spacing: 8,
      children: [
        for (final (index, swatch) in swatches.indexed)
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxSize),
              child: Semantics(
                selected: swatch.toARGB32() == selected.toARGB32(),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: swatch,
                      borderRadius: MuiRadius.sm,
                    ),
                    child: MInkWell(
                      borderRadius: MuiRadius.sm,
                      focusNode: _nodes[index],
                      onTap: () => widget.onSelected(swatch),
                      child: swatch.toARGB32() == selected.toARGB32()
                          ? Icon(
                              LucideIcons.check,
                              size: 15,
                              color: MColors.readableOn(swatch),
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    if (!pointer) return row;
    void move(int direction) {
      final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
      if (current >= 0) {
        _nodes[(current + direction) % _nodes.length].requestFocus();
      }
    }

    final right = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => move(-right),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => move(right),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => move(1),
      },
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        },
        child: row,
      ),
    );
  }
}

Color? parseHexColor(String raw) {
  var text = raw.trim().replaceAll(RegExp(r'[\s#＃]'), '');
  if (text.length > 1 && text[0] == '0' && (text[1] == 'x' || text[1] == 'X')) {
    text = text.substring(2);
  }
  if (text.length == 3) {
    text = text.split('').map((char) => '$char$char').join();
  }
  if (text.length != 6) return null;
  final value = int.tryParse(text, radix: 16);
  if (value == null) return null;
  return Color(0xFF000000 | value);
}

String hexOfColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

int _byteOf(double channel) => (channel * 255.0).round().clamp(0, 255);

HSLColor _hsvToHsl(HSVColor hsv) {
  final lightness = hsv.value * (1 - hsv.saturation / 2);
  final saturation = (lightness == 0 || lightness == 1)
      ? 0.0
      : (hsv.value - lightness) / math.min(lightness, 1 - lightness);
  return HSLColor.fromAHSL(
    hsv.alpha,
    hsv.hue,
    saturation.clamp(0.0, 1.0),
    lightness.clamp(0.0, 1.0),
  );
}

HSVColor _hslToHsv(HSLColor hsl) {
  final value =
      hsl.lightness +
      hsl.saturation * math.min(hsl.lightness, 1 - hsl.lightness);
  final saturation = value == 0 ? 0.0 : 2 * (1 - hsl.lightness / value);
  return HSVColor.fromAHSV(
    hsl.alpha,
    hsl.hue,
    saturation.clamp(0.0, 1.0),
    value.clamp(0.0, 1.0),
  );
}
