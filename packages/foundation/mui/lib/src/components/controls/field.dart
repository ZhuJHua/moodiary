import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/text/selection_controls.dart';
import 'package:mui/src/components/text/selection_magnifier.dart';

enum MFieldVariant { filled, plain }

class MField extends StatefulWidget {
  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? errorText;
  final String? helperText;

  /// Share with a [TextFieldTapRegion] around controls that belong to this field.
  final Object? groupId;

  /// In a multiline editor, submit on hardware Enter and insert a line break
  /// on Shift+Enter. The platform IME retains composition keys.
  final bool submitOnEnter;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final bool autofocus;
  final int? maxLength;
  final int? maxLines;
  final bool expands;
  final double? minHeight;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? leading;
  final Widget? trailing;
  final String? suffixText;
  final MFieldVariant variant;
  final bool showClear;
  final EdgeInsetsGeometry? contentPadding;

  const MField({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.errorText,
    this.helperText,
    this.groupId,
    this.submitOnEnter = false,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLength,
    this.maxLines = 1,
    this.expands = false,
    this.minHeight,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.autofillHints,
    this.focusNode,
    this.onSubmitted,
    this.onChanged,
    this.leading,
    this.trailing,
    this.suffixText,
    this.variant = MFieldVariant.filled,
    bool? showClear,
    this.contentPadding,
  }) : showClear = showClear ?? !obscureText,
       assert(
         !expands || maxLines == null,
         'expands and maxLines are mutually exclusive: when expands is true, '
         'the parent height determines the line count',
       );

  @override
  State<MField> createState() => _MFieldState();
}

class _MFieldState extends State<MField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  GlobalKey<EditableTextState> editableTextKey = GlobalKey<EditableTextState>();
  late final _gestures = TextSelectionGestureDetectorBuilder(delegate: this);
  Object get _groupId => widget.groupId ?? this;
  late var _controls = MTextSelectionControls(groupId: _groupId);
  TextEditingController? _localController;
  FocusNode? _localFocus;
  bool _hovered = false;
  bool _focusWithin = false;
  bool _showHandles = false;
  late bool _obscured = widget.obscureText;
  late String _lastText;
  final _length = ValueNotifier<int?>(null);
  List<TextInputFormatter>? _formatters;
  TargetPlatform? _formatterPlatform;

  List<TextInputFormatter> _inputFormatters(TargetPlatform platform) {
    if (platform != _formatterPlatform) {
      _formatterPlatform = platform;
      _formatters = null;
    }
    return _formatters ??= [
      ...?widget.inputFormatters,
      if (widget.maxLength case final limit?)
        LengthLimitingTextInputFormatter(
          limit,
          maxLengthEnforcement:
              LengthLimitingTextInputFormatter.getDefaultMaxLengthEnforcement(
                platform,
              ),
        ),
    ];
  }

  void _syncLength() {
    _length.value = (widget.maxLength ?? 0) > 0
        ? _lastText.characters.length
        : null;
  }

  void _focusChanged() => setState(() {});

  Color _color(MuiThemeData theme, Color color) => widget.enabled
      ? color
      : color.withValues(alpha: color.a * theme.states.disabledOpacity);

  TextStyle _style(MuiThemeData theme, TextStyle style) => widget.enabled
      ? style
      : style.copyWith(color: _color(theme, style.color!));

  TextEditingController get _controller =>
      widget.controller ?? (_localController ??= TextEditingController());
  FocusNode get _focus => widget.focusNode ?? (_localFocus ??= FocusNode());
  bool get _expands => widget.expands && !widget.obscureText;
  int? get _maxLines => widget.obscureText ? 1 : widget.maxLines;
  @override
  bool get forcePressEnabled => context.theme.platform == TargetPlatform.iOS;
  @override
  bool get selectionEnabled => widget.enabled;

  void _handleFieldChange() {
    if (!mounted) return;
    final text = _controller.text;
    final changed = text != _lastText;
    if (changed) {
      final emptyChanged = text.isEmpty != _lastText.isEmpty;
      _lastText = text;
      _syncLength();
      if (emptyChanged) setState(() {});
    }
    if (changed || !_controller.selection.isValid) {
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) editableTextKey.currentState?.hideToolbar(false);
        });
      } else {
        editableTextKey.currentState?.hideToolbar(false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _lastText = _controller.text;
    _syncLength();
    _controller.addListener(_handleFieldChange);
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(MField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId) {
      _controls = MTextSelectionControls(groupId: _groupId);
    }
    if (oldWidget.inputFormatters != widget.inputFormatters ||
        oldWidget.maxLength != widget.maxLength) {
      _formatters = null;
    }
    var resetEditable = false;
    if (oldWidget.controller != widget.controller) {
      resetEditable = true;
      (oldWidget.controller ?? _localController)?.removeListener(
        _handleFieldChange,
      );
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
      _controller.addListener(_handleFieldChange);
      _lastText = _controller.text;
    }
    if (resetEditable || oldWidget.maxLength != widget.maxLength) _syncLength();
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
      editableTextKey = GlobalKey<EditableTextState>();
    }
    if (oldWidget.obscureText != widget.obscureText) {
      _obscured = widget.obscureText;
    }
    if (widget.readOnly &&
        !oldWidget.readOnly &&
        _controller.selection.isCollapsed) {
      _showHandles = false;
    }
  }

  @override
  void dispose() {
    (widget.controller ?? _localController)?.removeListener(_handleFieldChange);
    (widget.focusNode ?? _localFocus)?.removeListener(_focusChanged);
    _localController?.dispose();
    _localFocus?.dispose();
    _length.dispose();
    super.dispose();
  }

  void _selectionChanged(
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    final platform = context.theme.platform;
    final desktop = platform.isDesktop;
    final allowCollapsed =
        !desktop &&
        !platform.isApple &&
        !widget.readOnly &&
        (_controller.text.isNotEmpty ||
            cause == SelectionChangedCause.longPress);
    final show =
        widget.enabled &&
        !(desktop && cause == null) &&
        _gestures.shouldShowSelectionToolbar &&
        _gestures.shouldShowSelectionHandles &&
        cause != SelectionChangedCause.keyboard &&
        (!selection.isCollapsed || allowCollapsed);
    if (show != _showHandles) setState(() => _showHandles = show);
    if (cause == SelectionChangedCause.longPress) {
      editableTextKey.currentState!.bringIntoView(selection.extent);
    } else if (cause == SelectionChangedCause.drag && desktop) {
      editableTextKey.currentState!.hideToolbar();
    }
  }

  void _handleSelectionHandleTapped() {
    if (_controller.selection.isCollapsed) {
      editableTextKey.currentState?.toggleToolbar();
    }
  }

  void _requestKeyboard() {
    if (!_controller.selection.isValid) {
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    editableTextKey.currentState!.requestKeyboard();
  }

  // EditableText rebuilds its selection overlay when this changes identity.
  static Widget _contextMenu(BuildContext _, EditableTextState state) =>
      MTextSelectionMenu.editable(state);

  bool get _composing {
    final range = _controller.value.composing;
    return range.isValid && !range.isCollapsed;
  }

  KeyEventResult _handleEnter(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!_focus.hasPrimaryFocus ||
        widget.readOnly ||
        event is KeyUpEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (_composing) return KeyEventResult.skipRemainingHandlers;
    if (keyboard.isShiftPressed) {
      final value = _controller.value;
      if (value.selection.isValid) {
        editableTextKey.currentState!.userUpdateTextEditingValue(
          value
              .replaced(value.selection, '\n')
              .copyWith(
                selection: TextSelection.collapsed(
                  offset: value.selection.start + 1,
                ),
              ),
          SelectionChangedCause.keyboard,
        );
      }
    } else if (event is KeyDownEvent) {
      widget.onSubmitted!(_controller.text);
    }
    return KeyEventResult.handled;
  }

  Widget _editable(MuiThemeData theme) {
    final platform = theme.platform;
    final apple = platform.isApple;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final style = _style(theme, theme.typography.bodyLarge.text);
    final selectionColor = theme.colors.selection;
    return ValueListenableBuilder<int?>(
      valueListenable: _length,
      builder: (context, length, child) => Semantics(
        label: widget.label ?? widget.hintText,
        enabled: widget.enabled,
        maxValueLength: (widget.maxLength ?? 0) > 0 ? widget.maxLength : null,
        currentValueLength: length,
        onTap: widget.enabled ? _requestKeyboard : null,
        onFocus: widget.enabled
            ? () {
                if (!_focus.canRequestFocus) return;
                if (_focus.hasFocus) {
                  editableTextKey.currentState!.requestKeyboard();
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
        child: child,
      ),
      child: MComposingScope(
        isComposing: () => _composing,
        child: EditableText(
          key: editableTextKey,
          groupId: _groupId,
          controller: _controller,
          focusNode: _focus,
          autofocus: widget.autofocus && widget.enabled,
          readOnly: widget.readOnly || !widget.enabled,
          obscureText: _obscured,
          style: style,
          maxLines: _maxLines,
          minLines: _expands ? null : 1,
          expands: _expands,
          keyboardType: widget.keyboardType,
          keyboardAppearance: theme.brightness,
          textInputAction:
              widget.textInputAction ?? (_maxLines == 1 ? .done : .newline),
          autofillHints: widget.enabled && !widget.readOnly
              ? widget.autofillHints
              : null,
          inputFormatters: _inputFormatters(platform),
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          cursorOpacityAnimates: !MediaQuery.disableAnimationsOf(context),
          cursorWidth: pointer ? 1.5 : 2,
          cursorHeight: pointer
              ? MediaQuery.textScalerOf(context).scale(style.fontSize!) * 1.15
              : null,
          cursorRadius: const Radius.circular(2),
          cursorColor: theme.colors.accentText,
          backgroundCursorColor: theme.colors.textMuted,
          paintCursorAboveText: apple,
          cursorOffset: apple
              ? Offset(-2 / MediaQuery.devicePixelRatioOf(context), 0)
              : null,
          autocorrectionTextRectColor: platform == TargetPlatform.iOS
              ? selectionColor
              : null,
          selectionColor: _focus.hasFocus ? selectionColor : null,
          selectionControls: _controls,
          showSelectionHandles: widget.enabled && _showHandles,
          onSelectionChanged: _selectionChanged,
          onSelectionHandleTapped: _handleSelectionHandleTapped,
          magnifierConfiguration: mTextMagnifierConfiguration,
          contextMenuBuilder: _contextMenu,
          rendererIgnoresPointer: true,
          mouseCursor: MouseCursor.defer,
        ),
      ),
    );
  }

  Widget? _trailing(bool pointer) {
    if (widget.trailing != null) return widget.trailing;
    if (!widget.enabled) return null;
    final clear =
        !widget.readOnly &&
        widget.showClear &&
        _controller.text.isNotEmpty &&
        (!pointer || _hovered || _focusWithin);
    if (!clear && !widget.obscureText) return null;
    return Row(
      mainAxisSize: .min,
      children: [
        if (widget.obscureText)
          MIconButton(
            size: .sm,
            icon: Icon(
              _obscured ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 18,
            ),
            tooltip: _obscured
                ? context.muiL10n.showPassword
                : context.muiL10n.hidePassword,
            onPressed: () => setState(() => _obscured = !_obscured),
          ),
        if (clear)
          MIconButton(
            size: .sm,
            icon: const Icon(LucideIcons.x, size: 18),
            tooltip: context.muiL10n.clearText,
            onPressed: () {
              _controller.clear();
              widget.onChanged?.call('');
            },
          ),
      ],
    );
  }

  Widget _frame(BuildContext context) {
    final theme = context.theme;
    final density = theme.density;
    final pointer = density.mode == MuiDensityMode.pointer;
    final plain = widget.variant == MFieldVariant.plain;
    final single = _maxLines == 1;
    final minHeight = single && !plain
        ? widget.minHeight ?? density.fieldMin
        : 0.0;
    final trailing = _trailing(pointer);
    final horizontal = pointer ? 12.0 : 16.0;
    final lineStyle = theme.typography.bodyLarge.text;
    final defaultVertical = pointer ? 4.0 : 13.0;
    final vertical = single
        ? ((minHeight - lineStyle.fontSize! * (lineStyle.height ?? 1)) / 2)
              .clamp(0.0, defaultVertical)
        : defaultVertical;
    final padding =
        widget.contentPadding ??
        (plain
            ? EdgeInsets.zero
            : EdgeInsetsDirectional.fromSTEB(
                widget.leading == null ? horizontal : 0,
                vertical,
                trailing == null ? horizontal : 0,
                vertical,
              ));
    final filled = !plain;
    final hovering = filled && _hovered && widget.enabled && !_focus.hasFocus;
    final radius = BorderRadius.circular(MuiRadius.forHeight(density.fieldMin));
    final BorderSide side;
    if (!filled) {
      side = BorderSide.none;
    } else if (_focus.hasFocus) {
      side = BorderSide(
        color: _color(
          theme,
          widget.errorText == null
              ? theme.colors.focus
              : theme.colors.danger.border,
        ),
        width: theme.borders.focusRing,
      );
    } else if (widget.errorText != null) {
      side = BorderSide(
        color: _color(theme, theme.colors.danger.border),
        width: theme.borders.thin,
      );
    } else if (hovering) {
      side = BorderSide(
        color: theme.colors.borderHover,
        width: theme.borders.thin,
      );
    } else {
      side = BorderSide.none;
    }
    final showHint = _controller.text.isEmpty && widget.hintText != null;
    final suffixVisible =
        _controller.text.isNotEmpty || (widget.enabled && _focus.hasFocus);
    Widget input = Stack(
      fit: _expands ? StackFit.expand : StackFit.loose,
      alignment: single
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.topStart,
      children: [
        _editable(theme),
        if (showHint)
          IgnorePointer(
            child: ExcludeSemantics(
              child: Text(
                widget.hintText!,
                maxLines: _maxLines,
                overflow: TextOverflow.clip,
                style: _style(theme, theme.typography.bodyLarge.textMuted),
              ),
            ),
          ),
      ],
    );
    if (widget.suffixText case final suffix?) {
      final editor = input;
      input = LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(child: editor),
            IgnorePointer(
              ignoring: !suffixVisible,
              child: Opacity(
                opacity: suffixVisible ? 1 : 0,
                child: ConstrainedBox(
                  constraints: constraints.loosen().copyWith(
                    maxWidth: constraints.maxWidth.isFinite
                        ? constraints.maxWidth * 0.45
                        : double.infinity,
                  ),
                  child: Text(
                    suffix,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(theme, theme.typography.bodyLarge.textMuted),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    Widget slot(Widget child) => MPointerFocus(
      enabled: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: density.fieldMin),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: IconTheme.merge(
            data: IconThemeData(
              color: theme.colors.textMuted,
              size: 18,
              opacity: !widget.enabled && child is Icon
                  ? theme.states.disabledOpacity
                  : null,
            ),
            child: widget.enabled || child is Icon
                ? child
                : Opacity(opacity: theme.states.disabledOpacity, child: child),
          ),
        ),
      ),
    );
    final box = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: MuiShape.decoration(borderRadius: radius, side: side),
      child: DecoratedBox(
        decoration: MuiShape.decoration(
          color: filled
              ? _color(
                  theme,
                  hovering ? theme.colors.fillHover : theme.colors.fill,
                )
              : null,
          borderRadius: radius,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Row(
            children: [
              if (widget.leading case final leading?) slot(leading),
              Expanded(
                child: Padding(padding: padding, child: input),
              ),
              if (trailing != null) slot(trailing),
            ],
          ),
        ),
      ),
    );
    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.text
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: TextFieldTapRegion(
        groupId: _groupId,
        child: ExcludeFocus(
          excluding: !widget.enabled,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent:
                widget.submitOnEnter &&
                    _maxLines != 1 &&
                    widget.enabled &&
                    widget.onSubmitted != null
                ? _handleEnter
                : null,
            onFocusChange: (value) => setState(() => _focusWithin = value),
            child: IgnorePointer(
              ignoring: !widget.enabled,
              child: _gestures.buildGestureDetector(
                behavior: HitTestBehavior.translucent,
                child: box,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (widget.label case final label?)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, bottom: 6),
              child: Text(
                label,
                style: _style(
                  theme,
                  theme.typography.labelMedium.emphasized.textMuted,
                ),
              ),
            ),
          ),
        Flexible(
          fit: _expands ? FlexFit.tight : FlexFit.loose,
          child: _frame(context),
        ),
        if (widget.errorText ?? widget.helperText case final message?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, top: 4),
              child: Text(
                message,
                style: theme.typography.bodySmall.withColor(
                  _color(
                    theme,
                    widget.errorText == null
                        ? theme.colors.textMuted
                        : theme.colors.danger.text,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
