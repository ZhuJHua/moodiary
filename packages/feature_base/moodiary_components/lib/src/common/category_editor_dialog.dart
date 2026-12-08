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
  final draft = _CategoryDraft(name: initialName, color: initialColor);
  final contentKey = GlobalKey<_CategoryEditorContentState>();
  final confirmed = await MAlert.show<bool>(
    context,
    content: _CategoryEditorContent(key: contentKey, draft: draft),
    actions: [
      MAction(label: context.l10n.common.cancel, role: .cancel, value: false),
      MAction(
        label: context.l10n.common.ok,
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
    final colors = context.theme.colors;
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        MField(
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
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in kCategoryPalette)
              GestureDetector(
                key: ValueKey('category-swatch-${c.toARGB32()}'),
                onTap: () => setState(() => widget.draft.color = c.toARGB32()),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: c,
                    shape: .circle,
                    border: .all(
                      color: widget.draft.color == c.toARGB32()
                          ? colors.text
                          : MColors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
