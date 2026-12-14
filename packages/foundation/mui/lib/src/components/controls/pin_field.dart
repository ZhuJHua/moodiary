import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

@visibleForTesting
const Duration kPinFieldShakeDuration = Duration(milliseconds: 320);

final _nonDigits = RegExp(r'[^0-9]');

class MPinFieldController extends TextEditingController {
  MPinFieldController({super.text});

  final _shakeListeners = <VoidCallback>[];

  void _addShakeListener(VoidCallback listener) =>
      _shakeListeners.add(listener);

  void _removeShakeListener(VoidCallback listener) =>
      _shakeListeners.remove(listener);

  void shake() {
    for (final listener in List<VoidCallback>.of(_shakeListeners)) {
      listener();
    }
  }

  void reject() {
    clear();
    shake();
  }
}

class MPinField extends StatefulWidget {
  const MPinField({
    super.key,
    this.length = defaultLength,
    this.controller,
    this.focusNode,
    this.obscureText = true,
    this.enabled = true,
    this.autofocus = false,
    this.errorText,
    this.semanticLabel,
    this.cellWidth = defaultCellWidth,
    this.cellHeight = defaultCellHeight,
    this.spacing = defaultSpacing,
    this.groupSize,
    this.groupSpacing = defaultGroupSpacing,
    this.onChanged,
    this.onCompleted,
  }) : assert(length > 0),
       assert(cellWidth > 0 && cellHeight > 0),
       assert(spacing >= 0),
       assert(groupSize == null || groupSize > 0),
       assert(groupSpacing >= 0);

  static const defaultLength = 4;
  static const defaultCellWidth = 44.0;
  static const defaultCellHeight = 52.0;
  static const defaultSpacing = 10.0;
  static const defaultGroupSpacing = 14.0;

  final int length;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool obscureText;
  final bool enabled;
  final bool autofocus;
  final String? errorText;
  final String? semanticLabel;
  final double cellWidth;
  final double cellHeight;
  final double spacing;
  final int? groupSize;
  final double groupSpacing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<MPinField> createState() => _MPinFieldState();
}

class _MPinFieldState extends State<MPinField>
    with SingleTickerProviderStateMixin {
  GlobalKey<EditableTextState> _editableKey = GlobalKey<EditableTextState>();
  TextEditingController? _localController;
  FocusNode? _localFocus;
  late final AnimationController _shakeCtrl = AnimationController(vsync: this);
  late List<TextInputFormatter> _formatters = [
    _PinInputFormatter(
      widget.length,
      onTextEdit: () => _userEditPending = true,
    ),
  ];

  late String _lastUserDigits;
  bool _wasComposing = false;
  bool _userEditPending = false;
  bool _sanitizing = false;

  TextEditingController get _controller =>
      widget.controller ?? (_localController ??= TextEditingController());

  FocusNode get _focus =>
      widget.focusNode ??
      (_localFocus ??= FocusNode(canRequestFocus: widget.enabled));

  bool _isComposing() {
    final range = _controller.value.composing;
    return range.isValid && !range.isCollapsed;
  }

  String _displayDigits() {
    final value = _controller.value;
    final composing = value.composing;
    final raw = composing.isValid && !composing.isCollapsed
        ? value.text.substring(0, composing.start.clamp(0, value.text.length)) +
              value.text.substring(composing.end.clamp(0, value.text.length))
        : value.text;
    final digits = raw.replaceAll(_nonDigits, '');
    return digits.length > widget.length
        ? digits.substring(0, widget.length)
        : digits;
  }

  void _attachController(TextEditingController controller) {
    controller.addListener(_handleControllerChange);
    if (controller is MPinFieldController) {
      controller._addShakeListener(_triggerShake);
    }
  }

  void _detachController(TextEditingController? controller) {
    if (controller == null) return;
    controller.removeListener(_handleControllerChange);
    if (controller is MPinFieldController) {
      controller._removeShakeListener(_triggerShake);
    }
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _triggerShake() {
    if (!mounted) return;
    MHaptics.error(context);
    final reduced =
        context
            .getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .disableAnimations ??
        false;
    final duration = reduced ? Duration.zero : kPinFieldShakeDuration;
    _shakeCtrl.duration = duration;
    if (duration != Duration.zero) {
      unawaited(_shakeCtrl.forward(from: 0));
    } else {
      _shakeCtrl.reset();
    }
  }

  void _emitUserChange(String digits) {
    if (!widget.enabled || digits == _lastUserDigits) return;
    _lastUserDigits = digits;
    MHaptics.selection(context);
    widget.onChanged?.call(digits);
    if (digits.length == widget.length) {
      widget.onCompleted?.call(digits);
    }
  }

  void _handleControllerChange() {
    if (!mounted || _sanitizing) return;
    final composing = _isComposing();
    if (_wasComposing && !composing) {
      _wasComposing = false;
      _userEditPending = false;
      final sanitized = _displayDigits();
      if (_controller.text != sanitized) {
        _sanitizing = true;
        try {
          _controller.value = TextEditingValue(
            text: sanitized,
            selection: TextSelection.collapsed(offset: sanitized.length),
          );
        } finally {
          _sanitizing = false;
        }
      }
      _emitUserChange(sanitized);
    } else {
      _wasComposing = composing;
      if (!composing && !_userEditPending) {
        _lastUserDigits = _displayDigits();
      }
    }
    setState(() {});
  }

  void _handleEditableChanged(String _) {
    _userEditPending = false;
    if (!mounted || _isComposing()) return;
    _emitUserChange(_displayDigits());
  }

  void _requestKeyboard() {
    if (!widget.enabled) return;
    if (!_controller.selection.isValid) {
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    if (!_focus.hasFocus) _focus.requestFocus();
    _editableKey.currentState?.requestKeyboard();
  }

  @override
  void initState() {
    super.initState();
    _lastUserDigits = _displayDigits();
    _wasComposing = _isComposing();
    _attachController(_controller);
    _focus.addListener(_focusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shakeCtrl.duration = context.motion(kPinFieldShakeDuration);
    if (_shakeCtrl.duration == Duration.zero) _shakeCtrl.reset();
  }

  @override
  void didUpdateWidget(MPinField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.length != widget.length) {
      _formatters = [
        _PinInputFormatter(
          widget.length,
          onTextEdit: () => _userEditPending = true,
        ),
      ];
    }
    var resetEditable = false;
    if (oldWidget.controller != widget.controller) {
      resetEditable = true;
      _detachController(oldWidget.controller ?? _localController);
      if (widget.controller == null) {
        _localController = TextEditingController.fromValue(
          oldWidget.controller!.value,
        );
      } else {
        final obsolete = _localController;
        _localController = null;
        if (obsolete != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            obsolete.dispose();
          });
        }
      }
      _attachController(_controller);
      _lastUserDigits = _displayDigits();
      _wasComposing = _isComposing();
    }
    if (oldWidget.focusNode != widget.focusNode) {
      resetEditable = true;
      (oldWidget.focusNode ?? _localFocus)?.removeListener(_focusChanged);
      if (widget.focusNode != null) {
        final obsolete = _localFocus;
        _localFocus = null;
        if (obsolete != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            obsolete.dispose();
          });
        }
      }
      _focus.addListener(_focusChanged);
    }
    if (resetEditable) {
      _editableKey = GlobalKey<EditableTextState>();
    }
    _focus.canRequestFocus = widget.enabled;
    if (widget.errorText != null && widget.errorText != oldWidget.errorText) {
      _triggerShake();
    }
  }

  @override
  void dispose() {
    _detachController(widget.controller ?? _localController);
    (widget.focusNode ?? _localFocus)?.removeListener(_focusChanged);
    _localController?.dispose();
    _localFocus?.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Color _color(MuiThemeData theme, Color color) => widget.enabled
      ? color
      : color.withValues(alpha: color.a * theme.states.disabledOpacity);

  double _shakeOffset(double v) => math.sin(v * math.pi * 4) * (1 - v) * 8.0;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final digits = _displayDigits();
    final activeIndex = digits.length.clamp(0, widget.length - 1);
    final hasError = widget.errorText != null;
    final radius = BorderRadius.circular(
      MuiRadius.forHeight(widget.cellHeight),
    );
    final label =
        widget.semanticLabel ??
        MuiLocalizations.of(
          context,
          allowFallback: true,
        ).pinCode(count: widget.length);

    final cells = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < widget.length; i++) ...[
            if (i > 0)
              SizedBox(
                width: widget.groupSize != null && i % widget.groupSize! == 0
                    ? widget.groupSpacing
                    : widget.spacing,
              ),
            _buildCell(
              context: context,
              theme: theme,
              colors: colors,
              radius: radius,
              digit: i < digits.length ? digits[i] : null,
              active: widget.enabled && _focus.hasFocus && i == activeIndex,
              hasError: hasError,
            ),
          ],
        ],
      ),
    );

    final editor = SizedBox(
      height: widget.cellHeight,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.text
            : SystemMouseCursors.basic,
        child: ExcludeFocus(
          excluding: !widget.enabled,
          child: IgnorePointer(
            ignoring: !widget.enabled,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: widget.enabled ? _requestKeyboard : null,
                    child: Opacity(
                      opacity: 0,
                      alwaysIncludeSemantics: true,
                      child: Semantics(
                        label: label,
                        enabled: widget.enabled,
                        maxValueLength: widget.length,
                        currentValueLength: digits.length,
                        onTap: widget.enabled ? _requestKeyboard : null,
                        onFocus: widget.enabled
                            ? () {
                                if (!_focus.canRequestFocus) return;
                                if (_focus.hasFocus) {
                                  _editableKey.currentState?.requestKeyboard();
                                } else {
                                  _focus.requestFocus();
                                }
                              }
                            : null,
                        onDidGainAccessibilityFocus:
                            defaultTargetPlatform.isDesktop && widget.enabled
                            ? _focus.requestFocus
                            : null,
                        onDidLoseAccessibilityFocus:
                            defaultTargetPlatform.isDesktop && widget.enabled
                            ? _focus.unfocus
                            : null,
                        child: MComposingScope(
                          isComposing: _isComposing,
                          child: EditableText(
                            key: _editableKey,
                            controller: _controller,
                            focusNode: _focus,
                            autofocus: widget.autofocus && widget.enabled,
                            readOnly: !widget.enabled,
                            obscureText: widget.obscureText,
                            rendererIgnoresPointer: true,
                            style: theme.typography.bodyLarge.text,
                            cursorColor: colors.accentText,
                            backgroundCursorColor: MColors.transparent,
                            selectionColor: MColors.transparent,
                            keyboardType: TextInputType.number,
                            keyboardAppearance: theme.brightness,
                            textInputAction: TextInputAction.done,
                            inputFormatters: _formatters,
                            onChanged: _handleEditableChanged,
                            enableInteractiveSelection: true,
                            showSelectionHandles: false,
                            showCursor: false,
                            autocorrect: false,
                            enableSuggestions: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(child: ExcludeSemantics(child: cells)),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _shakeCtrl,
          builder: (context, child) => Transform.translate(
            offset: Offset(_shakeOffset(_shakeCtrl.value), 0),
            child: child,
          ),
          child: editor,
        ),
        if (widget.errorText case final error?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: theme.typography.bodySmall.withColor(
                  _color(theme, colors.danger.text),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCell({
    required BuildContext context,
    required MuiThemeData theme,
    required MuiColors colors,
    required BorderRadius radius,
    required String? digit,
    required bool active,
    required bool hasError,
  }) {
    final BorderSide side;
    if (active) {
      side = BorderSide(
        width: theme.borders.focusRing,
        color: hasError ? colors.danger.border : colors.text,
      );
    } else if (hasError) {
      side = BorderSide(
        width: theme.borders.thin,
        color: _color(theme, colors.danger.border),
      );
    } else {
      side = BorderSide.none;
    }

    final Color fill = active ? colors.background : _color(theme, colors.fill);

    final Widget? content;
    if (digit != null && widget.obscureText) {
      content = Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _color(theme, colors.text),
        ),
      );
    } else if (digit != null) {
      content = Text(
        digit,
        style: theme.typography.headlineSmall.emphasized
            .withColor(_color(theme, colors.text))
            .tabular,
      );
    } else if (active) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          color: colors.text,
          borderRadius: BorderRadius.circular(1),
        ),
        child: const SizedBox(width: 2, height: 20),
      );
    } else {
      content = null;
    }

    return AnimatedContainer(
      duration: context.motion(theme.motion.fast),
      width: widget.cellWidth,
      height: widget.cellHeight,
      decoration: MuiShape.decoration(
        color: fill,
        borderRadius: radius,
        side: side,
      ),
      child: Center(child: content),
    );
  }
}

class _PinInputFormatter extends TextInputFormatter {
  const _PinInputFormatter(this.length, {required this.onTextEdit});

  final int length;
  final VoidCallback onTextEdit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }
    final oldDigits = oldValue.text.replaceAll(_nonDigits, '');
    var digits = newValue.text.replaceAll(_nonDigits, '');
    if (digits.length > length) {
      if (oldDigits.length == length &&
          newValue.text.startsWith(oldValue.text)) {
        final appended = newValue.text
            .substring(oldValue.text.length)
            .replaceAll(_nonDigits, '');
        digits = appended.length >= length
            ? appended.substring(0, length)
            : oldDigits;
      } else {
        digits = digits.substring(0, length);
      }
    }
    if (digits != oldValue.text) onTextEdit();
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
