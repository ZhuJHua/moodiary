import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

typedef LinkInput = ({String text, String href});

Future<LinkInput?> showLinkSheet(
  BuildContext context, {
  String text = '',
  String href = '',
}) {
  return MSheet.show<LinkInput>(
    context,
    builder: (_) => _LinkSheet(text: text, href: href),
  );
}

class _LinkSheet extends StatefulWidget {
  final String text;
  final String href;

  const _LinkSheet({required this.text, required this.href});

  @override
  State<_LinkSheet> createState() => _LinkSheetState();
}

class _LinkSheetState extends State<_LinkSheet> {
  late final _text = TextEditingController(text: widget.text);
  late final _href = TextEditingController(text: widget.href);
  final _hrefFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hrefFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _hrefFocus.dispose();
    _href.dispose();
    super.dispose();
  }

  void _submit() {
    final href = _href.text.trim();
    if (href.isEmpty) return;
    // Prefilled with a truncated selection; don't write it back unedited.
    final text = _text.text == widget.text ? '' : _text.text.trim();
    Navigator.of(context).pop((text: text, href: href));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MSheetScaffold<void>(
      icon: LucideIcons.link,
      title: widget.href.isEmpty
          ? l10n.editor.toolbar.addLinkTitle
          : l10n.editor.toolbar.editLinkTitle,
      actions: [
        MAction(label: context.l10n.common.cancel, role: .cancel),
        MAction(
          label: context.l10n.common.save,
          role: .confirm,
          isPrimary: true,
          onPressed: _submit,
        ),
      ],
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          MField(
            controller: _text,
            label: l10n.editor.toolbar.linkText,
            textInputAction: .next,
          ),
          MField(
            controller: _href,
            focusNode: _hrefFocus,
            label: l10n.editor.toolbar.linkUrl,
            autofocus: widget.text.isNotEmpty && widget.href.isEmpty,
            keyboardType: .url,
            textInputAction: .done,
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    );
  }
}

Future<String?> showDividerLabelSheet(BuildContext context, String? label) {
  final l10n = context.l10n;
  return MAlert.prompt(
    context,
    icon: LucideIcons.minus,
    title: l10n.editor.toolbar.dividerText,
    initialValue: label ?? '',
    hintText: l10n.editor.toolbar.dividerLabel,
    maxLength: 24,
    confirmLabel: l10n.common.save,
    cancelLabel: l10n.common.cancel,
  );
}

Future<String?> showMediaNameSheet(
  BuildContext context,
  String? name, {
  required bool required,
  String? suffix,
}) {
  final l10n = context.l10n;
  return MAlert.prompt(
    context,
    icon: LucideIcons.pencilLine,
    title: l10n.editor.toolbar.rename,
    initialValue: name ?? '',
    hintText: l10n.common.name,
    confirmLabel: l10n.common.save,
    cancelLabel: l10n.common.cancel,
    validator: required
        ? (value) => value.isEmpty
              ? l10n.sync.fieldRequired(field: l10n.common.name)
              : null
        : null,
    footer: suffix == null
        ? null
        : Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const .symmetric(horizontal: 4),
              child: Text(
                suffix,
                style: context.theme.typography.bodySmall.textMuted,
              ),
            ),
          ),
  );
}
