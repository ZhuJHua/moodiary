import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

const double _kAlertMaxWidth = 340;
const double _kAlertScreenPadding = 28;
const double _kActionHeight = 44;
const double _kActionGap = 8;
const double _kFieldHeight = 46;

abstract final class MAlert {
  static Future<T?> show<T>(
    BuildContext context, {
    String? title,
    String? message,
    Widget? content,
    IconData? icon,
    bool isDestructive = false,
    required List<MAction<T>> actions,
    MActionsLayout actionsLayout = .auto,
    bool barrierDismissible = true,
    String? acknowledgeLabel,
  }) {
    return _push<T>(
      context,
      barrierDismissible: barrierDismissible,
      builder: (_) => _AlertBody<T>(
        title: title,
        message: message,
        content: content,
        icon: icon,
        isDestructive: isDestructive,
        actions: actions,
        actionsLayout: actionsLayout,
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
        MAction(label: closeLabel ?? context.muiL10n.ok, isPrimary: true),
      ],
    );
  }

  static Future<String?> prompt(
    BuildContext context, {
    required String title,
    String? message,
    String? initialValue,
    String? hintText,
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
        hintText: hintText,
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
  final localizations = MaterialLocalizations.of(context);
  return navigator.push(
    _MAlertRoute<T>(
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColorValue: context.theme.colors.scrim.withValues(alpha: 0.32),
      barrierLabelText: localizations.modalBarrierDismissLabel,
      routeLabelText: localizations.dialogLabel,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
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

  _MAlertRoute({
    required this.builder,
    required this._barrierDismissible,
    required this.barrierColorValue,
    required this.barrierLabelText,
    required this.routeLabelText,
    required this.capturedThemes,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  Duration get transitionDuration => const Duration(milliseconds: 200);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 130);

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
    final viewPadding = MediaQuery.viewPaddingOf(context);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: routeLabelText,
      child: capturedThemes.wrap(
        _AlertScaffold(
          viewPadding: viewPadding,
          child: Builder(
            builder: (context) => Shortcuts(
              shortcuts: {
                if (context.theme.raw.platform == TargetPlatform.macOS)
                  const SingleActivator(LogicalKeyboardKey.period, meta: true):
                      const DismissIntent(),
              },
              child: Builder(builder: builder),
            ),
          ),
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
    final curve = animation.status == AnimationStatus.reverse
        ? Curves.easeInCubic
        : Curves.easeOutCubic;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, inner) {
        final t = curve.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.scale(scale: 0.92 + 0.08 * t, child: inner),
        );
      },
      child: child,
    );
  }
}

class _AlertScaffold extends StatelessWidget {
  final EdgeInsets viewPadding;
  final Widget child;

  const _AlertScaffold({required this.viewPadding, required this.child});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: .only(bottom: bottomInset),
      child: Padding(
        padding: .fromLTRB(
          _kAlertScreenPadding + viewPadding.left,
          24 + viewPadding.top,
          _kAlertScreenPadding + viewPadding.right,
          24 + (bottomInset > 0 ? 0 : viewPadding.bottom),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.theme.density.mode == MuiInputMode.pointer
                  ? 400
                  : _kAlertMaxWidth,
            ),
            child: Material(
              type: .card,
              color: context.theme.colors.surfaceContainerHigh,
              elevation: 8,
              shadowColor: context.theme.colors.shadow.withValues(alpha: 0.24),
              surfaceTintColor: Colors.transparent,
              borderRadius: .circular(context.theme.containerRadius(.modal)),
              clipBehavior: .antiAlias,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

bool _isLongForm(String message) =>
    message.contains('\n') || message.runes.length > 44;

class _AlertShell extends StatelessWidget {
  final String? title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final bool isDestructive;
  final Widget actions;

  const _AlertShell({
    this.title,
    this.message,
    this.content,
    this.icon,
    required this.isDestructive,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final pointer = context.theme.density.mode == MuiInputMode.pointer;
    final effectiveIcon =
        icon ?? (isDestructive ? LucideIcons.triangleAlert : null);

    return SingleChildScrollView(
      child: Padding(
        padding: const .fromLTRB(16, 20, 16, 16),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            if (pointer && (title != null || effectiveIcon != null))
              Row(
                children: [
                  if (effectiveIcon != null)
                    Icon(
                      effectiveIcon,
                      size: 32,
                      color: isDestructive
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
                  if (title != null && effectiveIcon != null)
                    const SizedBox(width: 12),
                  if (title != null)
                    Expanded(
                      child: Text(
                        title!,
                        style: typography.titleLarge.emphasized.onSurface,
                      ),
                    ),
                ],
              ),
            if (!pointer && effectiveIcon != null) ...[
              Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: .circle,
                    color: isDestructive
                        ? scheme.errorContainer
                        : scheme.secondaryContainer,
                  ),
                  child: Icon(
                    effectiveIcon,
                    size: 22,
                    color: isDestructive
                        ? scheme.onErrorContainer
                        : scheme.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (!pointer && title != null)
              Text(
                title!,
                textAlign: .center,
                style: typography.titleLarge.emphasized.onSurface,
              ),
            if (message != null) ...[
              if (title != null) const SizedBox(height: 8),
              Text(
                message!,
                textAlign: pointer || _isLongForm(message!) ? .start : .center,
                style: typography.bodyMedium.onSurfaceVariant,
              ),
            ],
            if (content != null) ...[
              if (title != null || message != null) const SizedBox(height: 16),
              content!,
            ],
            const SizedBox(height: 20),
            actions,
          ],
        ),
      ),
    );
  }
}

/// [acknowledgeLabel] 非空时在内容下方加一行 [MSelectMark] 勾选，
/// 未勾选前主操作与破坏性操作保持禁用。
class _AlertBody<T> extends StatefulWidget {
  final String? title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final bool isDestructive;
  final List<MAction<T>> actions;
  final MActionsLayout actionsLayout;
  final String? acknowledgeLabel;

  const _AlertBody({
    this.title,
    this.message,
    this.content,
    this.icon,
    required this.isDestructive,
    required this.actions,
    required this.actionsLayout,
    this.acknowledgeLabel,
  });

  @override
  State<_AlertBody<T>> createState() => _AlertBodyState<T>();
}

class _AlertBodyState<T> extends State<_AlertBody<T>> {
  bool _acknowledged = false;

  int _initialFocus(List<MAction<T>> actions) {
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
    return actions.indexWhere(
      (action) =>
          action.enabled &&
          (!destructive ||
              !action.isDestructive &&
                  !action.isPrimary &&
                  action.role != MActionRole.confirm),
    );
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
      isDestructive: widget.isDestructive,
      actions: MActionBar<T>(
        autofocusIndex: context.theme.density.mode == MuiInputMode.pointer
            ? _initialFocus(actions)
            : null,
        alert: true,
        layout: widget.actionsLayout,
        height: context.theme.density.mode == MuiInputMode.pointer
            ? context.theme.density.controlMd
            : _kActionHeight,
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
    return Center(
      child: MergeSemantics(
        child: Semantics(
          checked: value,
          child: MInkWell(
            borderRadius: MuiRadius.sm,
            onTap: () => onChanged(!value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const .symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: 22,
                        child: MSelectMark(selected: value),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        style: context.theme.typography.bodyMedium.onSurface,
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
  final String? hintText;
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
    this.hintText,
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
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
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

    final onSubmit = widget.onSubmit;
    if (onSubmit == null) {
      if (mounted) Navigator.of(context).pop(value);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    final dismissible = _route?.barrierDismissible ?? true;
    _route?.setBarrierDismissible(false);
    String? failure;
    try {
      failure = await onSubmit(value);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _route?.setBarrierDismissible(dismissible);
      }
    }
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(value);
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
        IgnorePointer(
          ignoring: _busy,
          child: Opacity(
            opacity: _busy ? context.theme.states.disabledOpacity : 1,
            child: footer,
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
        content: _withFooter(
          MField(
            controller: _controller,
            autofocus: true,
            minHeight: _kFieldHeight,
            hintText: widget.hintText,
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
          alert: true,
          layout: .auto,
          height: context.theme.density.mode == MuiInputMode.pointer
              ? context.theme.density.controlMd
              : _kActionHeight,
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
