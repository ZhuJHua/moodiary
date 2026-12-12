import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

typedef _Provider = AssetPickerViewerProvider<AssetEntity>;
typedef _Delegate =
    DefaultAssetPickerViewerBuilderDelegate<
      _Provider,
      DefaultAssetPickerProvider
    >;

/// The stock preview with mui controls, because the stock ones draw fixed or
/// page text colors on the accent.
class MoodiaryPickerViewerDelegate extends _Delegate {
  MoodiaryPickerViewerDelegate({
    required super.currentIndex,
    required super.previewAssets,
    required super.themeData,
    super.provider,
    super.selectedAssets,
    super.selectorProvider,
    super.previewThumbnailSize,
    super.specialPickerType,
    super.maxAssets,
    super.shouldReversePreview,
    super.selectPredicate,
    super.shouldAutoplayPreview,
    super.enableLivePhoto,
  });

  /// Swaps the delegate of the viewer built by the stock `viewAsset`.
  static Widget wrap(Widget viewer) {
    if (viewer
        is! AssetPickerViewer<
          AssetEntity,
          AssetPathEntity,
          _Provider,
          DefaultAssetPickerViewerBuilderDelegate
        >) {
      return viewer;
    }
    final stock = viewer.builder;
    return AssetPickerViewer<
      AssetEntity,
      AssetPathEntity,
      _Provider,
      MoodiaryPickerViewerDelegate
    >(
      builder: MoodiaryPickerViewerDelegate(
        currentIndex: stock.currentIndex,
        previewAssets: stock.previewAssets,
        themeData: stock.themeData,
        provider: stock.provider,
        selectedAssets: stock.selectedAssets,
        selectorProvider: stock.selectorProvider,
        previewThumbnailSize: stock.previewThumbnailSize,
        specialPickerType: stock.specialPickerType,
        maxAssets: stock.maxAssets,
        shouldReversePreview: stock.shouldReversePreview,
        selectPredicate: stock.selectPredicate,
        shouldAutoplayPreview: stock.shouldAutoplayPreview,
        enableLivePhoto: stock.enableLivePhoto,
      ),
    );
  }

  @override
  Widget confirmButton(BuildContext context) {
    return Consumer<_Provider>(
      builder: (context, provider, _) {
        final l10n = context.l10n;
        final count = provider.currentlySelectedAssets.length;
        final max = selectorProvider?.maxAssets ?? provider.maxAssets;
        final canConfirm =
            provider.isSelectedNotEmpty || selectedAssets == null;
        return MButton(
          size: .sm,
          label: count > 0 && max > 1
              ? l10n.picker.doneCount(count: count, max: max)
              : l10n.picker.done,
          onPressed: canConfirm ? () => _confirm(context, provider) : null,
        );
      },
    );
  }

  Future<void> _confirm(BuildContext context, _Provider provider) async {
    final navigator = Navigator.of(context);
    if (provider.isSelectedNotEmpty) {
      navigator.pop(provider.currentlySelectedAssets);
    } else if (await onChangingSelected(context, currentAsset, false)) {
      navigator.pop(
        provider.isSelectedNotEmpty
            ? provider.currentlySelectedAssets
            : [currentAsset],
      );
    }
  }

  @override
  Widget selectButton(BuildContext context) {
    return StreamBuilder<int>(
      initialData: currentIndex,
      stream: pageStreamController.stream,
      builder: (context, page) {
        final index = page.data!;
        final asset =
            previewAssets[shouldReversePreview
                ? previewAssets.length - index - 1
                : index];
        return Consumer<_Provider>(
          builder: (context, provider, _) {
            final selected = provider.currentlySelectedAssets.contains(asset);
            if (!selected && selectedMaximumAssets) {
              return const SizedBox.shrink();
            }
            void toggle() => onChangingSelected(context, asset, selected);
            return Align(
              alignment: .centerEnd,
              child: Semantics(
                selected: selected,
                label: selected
                    ? context.l10n.picker.a11yUnselect
                    : context.l10n.picker.a11ySelect,
                child: MInkWell(
                  onTap: toggle,
                  child: Padding(
                    padding: const .all(12),
                    child: MSelectMark(selected: selected, size: 24),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
