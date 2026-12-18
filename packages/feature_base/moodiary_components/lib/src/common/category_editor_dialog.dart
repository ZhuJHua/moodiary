import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class CategoryDraft {
  final String name;
  final int? color;

  const CategoryDraft({required this.name, required this.color});
}

Future<CategoryDraft?> showCategoryEditor(
  BuildContext context, {
  required String initialName,
  required int? initialColor,
}) async {
  final pointer = context.theme.density.mode == .pointer;
  final draft = _CategoryDraft(name: initialName, color: initialColor);
  final contentKey = GlobalKey<_CategoryEditorContentState>();
  final confirmed = await MAlert.show<bool>(
    context,
    title: pointer
        ? (initialName.isEmpty
              ? context.l10n.diary.categoryNew
              : context.l10n.desktop.editCategory)
        : null,
    content: _CategoryEditorContent(key: contentKey, draft: draft),
    actions: [
      MAction(label: context.l10n.common.cancel, role: .cancel, value: false),
      MAction(
        label: pointer ? context.l10n.common.save : context.l10n.common.ok,
        role: .confirm,
        value: true,
        isPrimary: true,
        onIntercept: () => contentKey.currentState?.validate() ?? false,
      ),
    ],
  );
  if (confirmed != true) return null;
  return CategoryDraft(name: draft.name.trim(), color: draft.color);
}

class _CategoryDraft {
  String name;
  int? color;

  _CategoryDraft({required this.name, required this.color});
}

class _CategoryEditorContent extends StatefulWidget {
  final _CategoryDraft draft;

  const _CategoryEditorContent({super.key, required this.draft});

  @override
  State<_CategoryEditorContent> createState() => _CategoryEditorContentState();
}

class _CategoryEditorContentState extends State<_CategoryEditorContent> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.draft.name,
  );

  bool _edited = false;

  bool validate() {
    final ok = widget.draft.name.trim().isNotEmpty;
    if (!ok && !_edited) setState(() => _edited = true);
    return ok;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pointer = context.theme.density.mode == .pointer;
    final selected = widget.draft.color == null
        ? MColors.transparent
        : Color(widget.draft.color!);
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        MField(
          label: pointer ? context.l10n.diary.categoryNameHint : null,
          controller: _controller,
          autofocus: true,
          showClear: false,
          textInputAction: .done,
          onSubmitted: (_) {
            if (validate()) Navigator.of(context).pop(true);
          },
          hintText: context.l10n.diary.categoryNameHint,
          errorText: _edited && widget.draft.name.trim().isEmpty
              ? context.l10n.diary.categoryNameEmpty
              : null,
          onChanged: (value) => setState(() {
            _edited = true;
            widget.draft.name = value;
          }),
        ),
        const SizedBox(height: 16),
        Text(
          context.l10n.diary.categoryColorLabel,
          style: context.theme.typography.labelMedium.textMuted,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: pointer ? 260 : null,
          child: MSwatchGrid(
            selectionRing: pointer,
            swatches: kCategoryPalette,
            selected: selected,
            onSelected: (color) =>
                setState(() => widget.draft.color = color.toARGB32()),
          ),
        ),
      ],
    );
  }
}
