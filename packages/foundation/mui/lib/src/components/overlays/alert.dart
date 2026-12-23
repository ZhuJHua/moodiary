import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui/src/components/overlays/action_bar.dart' show MActionBar;
import 'package:mui/src/components/overlays/dialog_presentation.dart';
import 'package:mui/src/components/primitives/icon_disc.dart';

const double _kAlertMaxWidth = 340;
const double _kAlertPointerMaxWidth = 400;
const double _kAlertTouchActionInset = 12;
const double _kActionHeight = 44;
const double _kActionGap = 8;

abstract final class MAlert {
  static MProgressHandle<T> progress<T>(
    BuildContext context, {
    required String title,
    String? label,
    void Function()? onShown,
    String? pauseLabel,
    VoidCallback? onPause,
  }) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final state = ValueNotifier<(double?, String?)>((null, label));
    final route = _alertRoute<T>(
      context,
      navigator,
      barrierDismissible: false,
      blockBack: true,
      onShown: onShown,
      onDispose: state.dispose,
      builder: (_) => _AlertShell(
        title: title,
        isDestructive: false,
        content: ValueListenableBuilder<(double?, String?)>(
          valueListenable: state,
          builder: (context, progress, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: context.theme.spacing.md,
            children: [
              MProgressBar(value: progress.$1),
              if (onPause != null && pauseLabel != null)
                MButton(label: pauseLabel, onPressed: onPause),
              if (progress.$2 case final text?)
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.typography.bodySmall.textMuted,
                ),
            ],
          ),
        ),
      ),
    );
    return MProgressHandle._(route, state, navigator.push(route));
  }

  static Future<T?> show<T>(
    BuildContext context, {
    String? title,
    String? message,
    Widget? content,
    IconData? icon,
    MuiStatus? pointerIconStatus,
    bool isDestructive = false,
    required List<MAction<T>> actions,
    MActionsLayout actionsLayout = .auto,
    bool barrierDismissible = true,
    bool showCloseButton = false,
    String? acknowledgeLabel,
  }) {
    assert(
      actions.length <= 2,
      'MAlert supports at most 2 actions; use MSelect or MMenu for option lists '
      'or showCloseButton for a dismissible two-choice dialog.',
    );
    return _push<T>(
      context,
      barrierDismissible: barrierDismissible,
      builder: (_) => _AlertBody<T>(
        title: title,
        message: message,
        content: content,
        icon: icon,
        pointerIconStatus: pointerIconStatus,
        isDestructive: isDestructive,
        actions: actions,
        actionsLayout: actionsLayout,
        showCloseButton: showCloseButton,
        acknowledgeLabel: acknowledgeLabel,
      ),
    );
  }

  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    String? message,
    Widget? content,
    String? confirmLabel,
    String? cancelLabel,
    bool isDestructive = false,
    IconData? icon,
    MuiStatus? pointerIconStatus,
    MActionsLayout actionsLayout = .auto,
    bool barrierDismissible = true,
    String? acknowledgeLabel,
  }) async {
    final l10n = context.muiL10n;
    final result = await MAlert.show<bool>(
      context,
      title: title,
      message: message,
      content: content,
      icon: icon,
      pointerIconStatus: pointerIconStatus,
      isDestructive: isDestructive,
      actionsLayout: actionsLayout,
      barrierDismissible: barrierDismissible,
      acknowledgeLabel: acknowledgeLabel,
      actions: [
        MAction(label: cancelLabel ?? l10n.cancel, role: .cancel, value: false),
        MAction(
          label: confirmLabel ?? l10n.ok,
          value: true,
          role: .confirm,
          isPrimary: !isDestructive,
          isDestructive: isDestructive,
        ),
      ],
    );
    return result ?? false;
  }

  static Future<void> notice(
    BuildContext context, {
    required String title,
    String? message,
    Widget? content,
    String? closeLabel,
    IconData? icon,
  }) {
    return MAlert.show<void>(
      context,
      title: title,
      message: message,
      content: content,
      icon: icon,
      actions: [
        MAction(
          label: closeLabel ?? context.muiL10n.ok,
          role: .confirm,
          isPrimary: true,
        ),
      ],
    );
  }

  /// Returns null on cancellation. An empty string is a valid submission
  /// unless the caller's validator rejects it.
  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    String? message,
    String? initialValue,
    TextSelection? initialSelection,
    String? hintText,
    String? label,
    String? helperText,
    bool? showClear,
    bool showCloseButton = false,
    String? confirmLabel,
    String? cancelLabel,
    IconData? icon,
    bool isDestructive = false,
    bool obscureText = false,
    bool trim = true,
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String value)? validator,
    Future<String?> Function(String value)? onSubmit,
    Widget? footer,
    bool barrierDismissible = true,
  }) {
    return _push<String>(
      context,
      barrierDismissible: barrierDismissible,
      builder: (_) => _PromptBody(
        title: title,
        message: message,
        initialValue: initialValue,
        initialSelection: initialSelection,
        hintText: hintText,
        label: label,
        helperText: helperText,
        showClear: showClear,
        showCloseButton: showCloseButton,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        icon: icon,
        isDestructive: isDestructive,
        obscureText: obscureText,
        trim: trim,
        maxLength: maxLength,
        maxLines: maxLines,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        onSubmit: onSubmit,
        footer: footer,
      ),
    );
  }
}

Future<T?> _push<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  required bool barrierDismissible,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _alertRoute<T>(
      context,
      navigator,
      builder: builder,
      barrierDismissible: barrierDismissible,
    ),
  );
}

final class MProgressHandle<T> {
  final Route<T> _route;
  final ValueNotifier<(double?, String?)> _state;
  final Future<T?> result;

  MProgressHandle._(this._route, this._state, this.result);

  void update({double? value, String? label}) {
    if (_route.isActive) _state.value = (value?.clamp(0.0, 1.0), label);
  }

  void close([T? result]) {
    if (_route.isActive) _route.navigator!.removeRoute(_route, result);
  }
}

_MAlertRoute<T> _alertRoute<T>(
  BuildContext context,
  NavigatorState navigator, {
  required WidgetBuilder builder,
  required bool barrierDismissible,
  bool blockBack = false,
  VoidCallback? onShown,
  VoidCallback? onDispose,
}) {
  final localizations = MuiLocalizations.of(context, allowFallback: true);
  return _MAlertRoute<T>(
    blockBack: blockBack,
    onShown: onShown,
    onDispose: onDispose,
    builder: builder,
    barrierDismissible: barrierDismissible,
    disableAnimations: MediaQuery.disableAnimationsOf(context),
    barrierColorValue: context.theme.colors.scrim.withValues(
      alpha: context.theme.states.barrierOpacity,
    ),
    barrierLabelText: localizations.modalBarrierDismissLabel,
    routeLabelText: localizations.dialogLabel,
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
  );
}

class _MAlertRoute<T> extends PopupRoute<T> {
  final WidgetBuilder builder;
  final Color barrierColorValue;
  final String barrierLabelText;

  final String routeLabelText;
  final CapturedThemes capturedThemes;

  bool _barrierDismissible;
  final bool disableAnimations;
  final bool blockBack;
  final VoidCallback? onShown;
  final VoidCallback? onDispose;

  @override
  RoutePopDisposition get popDisposition =>
      blockBack ? RoutePopDisposition.doNotPop : super.popDisposition;

  _MAlertRoute({
    required this.builder,
    required this.blockBack,
    this.onShown,
    this.onDispose,
    required this._barrierDismissible,
    required this.disableAnimations,
    required this.barrierColorValue,
    required this.barrierLabelText,
    required this.routeLabelText,
    required this.capturedThemes,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    if (onShown case final start?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isActive) start();
      });
    }
    return future;
  }

  CurvedAnimation? _transition;

  @override
  void dispose() {
    _transition?.dispose();
    onDispose?.call();
    super.dispose();
  }

  @override
  Duration get transitionDuration =>
      disableAnimations ? Duration.zero : const Duration(milliseconds: 200);

  @override
  Duration get reverseTransitionDuration =>
      disableAnimations ? Duration.zero : const Duration(milliseconds: 130);

  @override
  bool get barrierDismissible => _barrierDismissible;

  @override
  Color get barrierColor => barrierColorValue;

  @override
  String get barrierLabel => barrierLabelText;

  void setBarrierDismissible(bool value) {
    if (_barrierDismissible == value) return;
    _barrierDismissible = value;
    changedInternalState();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return capturedThemes.wrap(
      Builder(
        builder: (context) => ModalDialogShell(
          constraints: BoxConstraints(
            maxWidth: context.theme.density.mode == MuiDensityMode.pointer
                ? _kAlertPointerMaxWidth
                : _kAlertMaxWidth,
          ),
          semanticLabel: routeLabelText,
          disableAnimations: disableAnimations,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (disableAnimations || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final progress = _transition ??= CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: progress.drive(Tween(begin: .92, end: 1.0)),
        child: child,
      ),
    );
  }
}

bool _isLongForm(String message) =>
    message.contains('\n') || message.runes.length > 44;

BorderRadius? _alertButtonRadius(BuildContext context) =>
    context.theme.density.mode == MuiDensityMode.pointer
    ? null
    : MuiRadius.inside(
        MuiRadius.of(context) ?? context.theme.containerBorderRadius(.modal),
        _kAlertTouchActionInset,
      );

class _AlertShell extends StatelessWidget {
  final String? title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final MuiStatus? pointerIconStatus;
  final bool isDestructive;
  final bool showCloseButton;
  final double touchContentHorizontalInset;
  final Widget? actions;

  const _AlertShell({
    this.title,
    this.message,
    this.content,
    this.icon,
    this.pointerIconStatus,
    required this.isDestructive,
    this.showCloseButton = false,
    this.touchContentHorizontalInset = 20,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    final effectiveIcon =
        icon ?? (isDestructive ? LucideIcons.triangleAlert : null);
    final closeButton = showCloseButton
        ? MIconButton(
            icon: const Icon(LucideIcons.x),
            size: .sm,
            tone: .plain,
            tooltip: context.muiL10n.close,
            onPressed: () => Navigator.of(context).maybePop(),
          )
        : null;
    final hasPointerHeader =
        pointer &&
        (title != null || effectiveIcon != null || closeButton != null);

    final body = Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (hasPointerHeader)
          Row(
            crossAxisAlignment: effectiveIcon != null ? .center : .start,
            children: [
              if (effectiveIcon != null)
                Icon(
                  effectiveIcon,
                  size: 32,
                  color: isDestructive
                      ? scheme.danger.text
                      : pointerIconStatus == null
                      ? scheme.textMuted
                      : scheme.status(pointerIconStatus!).text,
                ),
              if (title != null && effectiveIcon != null)
                const SizedBox(width: 12),
              if (title != null)
                Expanded(
                  child: Text(
                    title!,
                    style: typography.titleLarge.emphasized.text,
                  ),
                )
              else if (closeButton != null)
                const Spacer(),
              if (closeButton != null) ...[
                if (title != null) const SizedBox(width: 8),
                closeButton,
              ],
            ],
          ),
        if (!pointer && effectiveIcon != null) ...[
          Center(
            child: IconDisc(
              icon: effectiveIcon,
              size: 44,
              iconSize: 22,
              isDestructive: isDestructive,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (!pointer && title != null)
          Padding(
            padding: closeButton != null && effectiveIcon == null
                ? const .symmetric(horizontal: 32)
                : EdgeInsets.zero,
            child: Text(
              title!,
              textAlign: .center,
              style: typography.titleLarge.emphasized.text,
            ),
          ),
        if (!pointer &&
            closeButton != null &&
            effectiveIcon == null &&
            title == null)
          const SizedBox(height: 28),
        if (message != null) ...[
          if (title != null || hasPointerHeader) const SizedBox(height: 8),
          Text(
            message!,
            textAlign: pointer || _isLongForm(message!) ? .start : .center,
            style: typography.bodyMedium.textMuted,
          ),
        ],
        if (content != null && pointer) ...[
          if (title != null || message != null || hasPointerHeader)
            const SizedBox(height: 16),
          content!,
        ],
      ],
    );

    if (pointer) {
      return SingleChildScrollView(
        child: Padding(
          padding: const .fromLTRB(16, 20, 16, 16),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              body,
              if (actions case final buttons?) ...[
                const SizedBox(height: 20),
                buttons,
              ],
            ],
          ),
        ),
      );
    }

    final hasTouchHeader =
        effectiveIcon != null ||
        title != null ||
        message != null ||
        closeButton != null;
    final touchColumn = Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      children: [
        if (hasTouchHeader)
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              content == null && actions == null ? 20 : 0,
            ),
            child: body,
          ),
        if (content != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              touchContentHorizontalInset,
              hasTouchHeader ? 16 : 20,
              touchContentHorizontalInset,
              actions == null ? 20 : 0,
            ),
            child: content,
          ),
        if (actions case final buttons?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _kAlertTouchActionInset,
              20,
              _kAlertTouchActionInset,
              _kAlertTouchActionInset,
            ),
            child: buttons,
          ),
      ],
    );
    return SingleChildScrollView(
      child: closeButton == null
          ? touchColumn
          : Stack(
              children: [
                touchColumn,
                PositionedDirectional(top: 8, end: 8, child: closeButton),
              ],
            ),
    );
  }
}

/// When [acknowledgeLabel] is non-null, adds an [MSelectMark] row below the
/// content and keeps primary and destructive actions disabled until checked.
class _AlertBody<T> extends StatefulWidget {
  final String? title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final MuiStatus? pointerIconStatus;
  final bool isDestructive;
  final List<MAction<T>> actions;
  final MActionsLayout actionsLayout;
  final bool showCloseButton;
  final String? acknowledgeLabel;

  const _AlertBody({
    this.title,
    this.message,
    this.content,
    this.icon,
    this.pointerIconStatus,
    required this.isDestructive,
    required this.actions,
    required this.actionsLayout,
    required this.showCloseButton,
    this.acknowledgeLabel,
  });

  @override
  State<_AlertBody<T>> createState() => _AlertBodyState<T>();
}

class _AlertBodyState<T> extends State<_AlertBody<T>> {
  bool _acknowledged = false;

  int? _initialFocus(List<MAction<T>> actions) {
    final destructive =
        widget.isDestructive || actions.any((action) => action.isDestructive);
    final index = actions.indexWhere(
      (action) =>
          action.enabled &&
          (destructive
              ? action.role == MActionRole.cancel
              : action.role == MActionRole.confirm || action.isPrimary),
    );
    if (index >= 0) return index;
    final fallback = actions.indexWhere(
      (action) =>
          action.enabled &&
          (!destructive ||
              !action.isDestructive &&
                  !action.isPrimary &&
                  action.role != MActionRole.confirm),
    );
    return fallback >= 0 ? fallback : null;
  }

  List<MAction<T>> _gatedActions() {
    if (widget.acknowledgeLabel == null || _acknowledged) return widget.actions;
    return [
      for (final action in widget.actions)
        if (action.isPrimary || action.isDestructive)
          MAction<T>(
            label: action.label,
            value: action.value,
            role: action.role,
            isPrimary: action.isPrimary,
            isDestructive: action.isDestructive,
            enabled: false,
            busy: action.busy,
            onPressed: action.onPressed,
            onIntercept: action.onIntercept,
            onSubmit: action.onSubmit,
          )
        else
          action,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.acknowledgeLabel;
    final acknowledge = label == null
        ? null
        : _AcknowledgeRow(
            label: label,
            value: _acknowledged,
            onChanged: (value) => setState(() => _acknowledged = value),
          );
    final content = widget.content;
    final actions = _gatedActions();
    return _AlertShell(
      title: widget.title,
      message: widget.message,
      content: acknowledge == null
          ? content
          : content == null
          ? acknowledge
          : Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [content, const SizedBox(height: 8), acknowledge],
            ),
      icon: widget.icon,
      pointerIconStatus: widget.pointerIconStatus,
      isDestructive: widget.isDestructive,
      showCloseButton: widget.showCloseButton,
      actions: MActionBar<T>(
        autofocusIndex: _initialFocus(actions),
        trailing: context.theme.density.mode == MuiDensityMode.pointer,
        layout: widget.actionsLayout,
        height: context.theme.density.mode == MuiDensityMode.pointer
            ? context.theme.density.controlMd
            : _kActionHeight,
        buttonRadius: _alertButtonRadius(context),
        gap: _kActionGap,
        actions: actions,
      ),
    );
  }
}

class _AcknowledgeRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _AcknowledgeRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final density = context.theme.density;
    final pointer = density.mode == MuiDensityMode.pointer;
    final minHeight = pointer ? density.controlMd : density.hitTarget;
    return Align(
      alignment: pointer ? AlignmentDirectional.centerStart : Alignment.center,
      child: MergeSemantics(
        child: Semantics(
          checked: value,
          child: MInkWell(
            semanticButton: false,
            borderRadius: BorderRadius.circular(MuiRadius.forHeight(minHeight)),
            onTap: () => onChanged(!value),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pointer ? 4 : 8),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    MSelectMark(selected: value),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        style: context.theme.typography.bodyMedium.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PromptBody extends StatefulWidget {
  final String title;
  final String? message;
  final String? initialValue;
  final TextSelection? initialSelection;
  final String? hintText;
  final String? label;
  final String? helperText;
  final bool? showClear;
  final bool showCloseButton;
  final String? confirmLabel;
  final String? cancelLabel;
  final IconData? icon;
  final bool isDestructive;
  final bool obscureText;
  final bool trim;
  final int? maxLength;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String value)? validator;
  final Future<String?> Function(String value)? onSubmit;
  final Widget? footer;

  const _PromptBody({
    required this.title,
    this.message,
    this.initialValue,
    this.initialSelection,
    this.hintText,
    this.label,
    this.helperText,
    this.showClear,
    required this.showCloseButton,
    this.confirmLabel,
    this.cancelLabel,
    this.icon,
    required this.isDestructive,
    required this.obscureText,
    required this.trim,
    this.maxLength,
    required this.maxLines,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.onSubmit,
    this.footer,
  });

  @override
  State<_PromptBody> createState() => _PromptBodyState();
}

class _PromptBodyState extends State<_PromptBody> {
  late final TextEditingController _controller =
      TextEditingController.fromValue(
        TextEditingValue(
          text: widget.initialValue ?? '',
          selection:
              widget.initialSelection ??
              const TextSelection.collapsed(offset: -1),
        ),
      );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _value => widget.trim ? _controller.text.trim() : _controller.text;

  _MAlertRoute<String>? get _route =>
      ModalRoute.of(context) as _MAlertRoute<String>?;

  Future<void> _submit() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final value = _value;

    final syncError = widget.validator?.call(value);
    if (syncError != null) {
      setState(() => _error = syncError);
      return;
    }

    final route = _route;
    final onSubmit = widget.onSubmit;
    if (onSubmit == null) {
      if (mounted) Navigator.of(context).pop(value);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final dismissible = route?.barrierDismissible ?? true;
    route?.setBarrierDismissible(false);
    String? failure;
    try {
      failure = await onSubmit(value);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        route?.setBarrierDismissible(dismissible);
      }
    }
    if (!mounted) return;
    if (failure == null) {
      if (route == null) {
        Navigator.of(context).pop(value);
      } else if (route.isActive) {
        final navigator = route.navigator ?? Navigator.of(context);
        if (route.isCurrent) {
          navigator.pop(value);
        } else {
          navigator.removeRoute(route, value);
        }
      }
    } else {
      setState(() => _error = failure);
    }
  }

  Widget _withFooter(Widget field) {
    final footer = widget.footer;
    if (footer == null) return field;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 4,
      children: [
        field,
        ExcludeFocus(
          excluding: _busy,
          child: IgnorePointer(
            ignoring: _busy,
            child: Opacity(
              opacity: _busy ? context.theme.states.disabledOpacity : 1,
              child: footer,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.muiL10n;

    return PopScope(
      canPop: !_busy,
      child: _AlertShell(
        title: widget.title,
        message: widget.message,
        icon: widget.icon,
        isDestructive: widget.isDestructive,
        touchContentHorizontalInset: _kAlertTouchActionInset,
        showCloseButton: widget.showCloseButton,
        content: _withFooter(
          MField(
            controller: _controller,
            autofocus: true,
            hintText: widget.hintText,
            label: widget.label,
            helperText: widget.helperText,
            showClear: widget.showClear,
            errorText: _error,
            enabled: !_busy,
            obscureText: widget.obscureText,
            maxLength: widget.maxLength,
            maxLines: widget.maxLines,
            keyboardType: widget.keyboardType,
            inputFormatters: widget.inputFormatters,
            onSubmitted: (_) => _submit(),
          ),
        ),
        actions: MActionBar<String>(
          trailing: context.theme.density.mode == MuiDensityMode.pointer,
          layout: .auto,
          height: context.theme.density.mode == MuiDensityMode.pointer
              ? context.theme.density.controlMd
              : _kActionHeight,
          buttonRadius: _alertButtonRadius(context),
          gap: _kActionGap,
          actions: [
            MAction(
              role: .cancel,
              label: widget.cancelLabel ?? l10n.cancel,
              enabled: !_busy,
            ),
            MAction(
              role: .confirm,
              label: widget.confirmLabel ?? l10n.ok,
              isPrimary: !widget.isDestructive,
              isDestructive: widget.isDestructive,
              busy: _busy,
              enabled: !_busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
