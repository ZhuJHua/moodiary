import 'package:moodiary_mobile/app/picker/asset_thumb_image.dart';
import 'package:moodiary_mobile/app/picker/i18n/localizations.dart';
import 'package:moodiary_mobile/app/picker/picker_route.dart';
import 'package:moodiary_mobile/app/picker/picker_scope.dart';
import 'package:moodiary_mobile/app/picker/picker_viewer_delegate.dart';
import 'package:mui/mui.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:wechat_picker_library/wechat_picker_library.dart';

class MoodiaryPickerDelegate
    extends DefaultAssetPickerBuilderDelegate<DefaultAssetPickerProvider> {
  MoodiaryPickerDelegate({
    required super.provider,
    required super.initialPermission,
    required this.mui,
    required this.recentLabel,
    super.textDelegate,
    super.specialItems,
    super.shouldRevertGrid = false,
  }) : super(
         themeColor: mui.colors.accent,
         pathNameBuilder: _pathName(recentLabel),
         viewerPageRouteBuilder: (viewer) {
           final preview = MoodiaryPickerViewerDelegate.wrap(viewer);
           return AssetPickerViewerPageRoute(
             builder: (_) => PickerScope(theme: mui, child: preview),
           );
         },
         limitedPermissionOverlayPredicate: (_) => false,
       );

  final MuiThemeData mui;
  final String recentLabel;

  static PathNameBuilder<AssetPathEntity> _pathName(String recent) =>
      (path) => path.isAll ? recent : path.name;

  MuiThemeData get _t => mui;

  @override
  late final theme = () {
    final colors = mui.colors;
    final canvas = Color.alphaBlend(colors.fill, colors.background);
    final base = AssetPicker.themeData(
      colors.accent,
      light: mui.brightness == Brightness.light,
    );
    return base.copyWith(
      platform: mui.platform,
      colorScheme: base.colorScheme.copyWith(
        primary: colors.accent,
        onPrimary: colors.onAccent,
        secondary: colors.accent,
        onSecondary: colors.onAccent,
        surface: colors.background,
        onSurface: colors.text,
        error: colors.danger.text,
      ),
      primaryColor: colors.background,
      canvasColor: canvas,
      scaffoldBackgroundColor: colors.background,
      cardColor: colors.background,
      dividerColor: colors.divider,
      unselectedWidgetColor: colors.textMuted,
      focusColor: colors.fillHover,
      splashColor: colors.text.withValues(alpha: 0.12),
      iconTheme: IconThemeData(color: colors.text),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: colors.background,
        foregroundColor: colors.text,
        iconTheme: IconThemeData(color: colors.text),
      ),
      bottomAppBarTheme: base.bottomAppBarTheme.copyWith(color: canvas),
    );
  }();

  static const double _badgeSize = 20;

  Future<void> _manageLimited() =>
      PhotoManager.presentLimited(type: provider.requestType);

  @override
  void initState(
    covariant AssetPickerState<
      AssetEntity,
      AssetPathEntity,
      DefaultAssetPickerBuilderDelegate
    >
    state,
  ) {
    super.initState(state);
    presentLimitedTapGestureRecognizer?.onTap = _manageLimited;
  }

  @override
  Widget emptyIndicator(BuildContext context) {
    final pickerL10n = context.pickerL10n;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: .min,
        spacing: 16,
        children: [
          Text(
            isPermissionLimited
                ? (provider.requestType == RequestType.video
                      ? pickerL10n.limitedEmptyVideos
                      : pickerL10n.limitedEmptyImages)
                : textDelegate.emptyList,
            style: _t.typography.bodyLarge.textMuted,
            textAlign: .center,
          ),
          if (isPermissionLimited)
            MButton(label: pickerL10n.limitedManage, onPressed: _manageLimited),
        ],
      ),
    );
  }

  @override
  Widget imageAndVideoItemBuilder(
    BuildContext context,
    int index,
    AssetEntity asset,
  ) {
    final size = gridThumbnailSize;
    return LocallyAvailableBuilder(
      asset: asset,
      isOriginal: false,
      withSubtype: false,
      thumbnailOption: ThumbnailOption(size: size),
      builder: (context, asset) => Stack(
        fit: .expand,
        children: [
          ColoredBox(color: _t.colors.fill),
          RepaintBoundary(
            child: Image(
              image: AssetThumbImage(
                asset,
                width: size.width,
                height: size.height,
              ),
              fit: .cover,
              gaplessPlayback: true,
              errorBuilder: (context, _, _) => Center(
                child: Icon(
                  LucideIcons.imageOff,
                  size: 20,
                  color: _t.colors.textMuted,
                ),
              ),
            ),
          ),
          if (asset.type == AssetType.video) videoIndicator(context, asset),
        ],
      ),
    );
  }

  @override
  Widget selectedBackdrop(BuildContext context, int index, AssetEntity asset) {
    return Positioned.fill(
      child: GestureDetector(
        behavior: .opaque,
        onTap: isPreviewEnabled ? () => viewAsset(context, index, asset) : null,
        child: Consumer<DefaultAssetPickerProvider>(
          builder: (context, p, _) {
            final selected = p.selectedAssets.contains(asset);
            if (!selected) return const SizedBox.expand();
            return ColoredBox(color: _t.colors.scrim.withValues(alpha: 0.38));
          },
        ),
      ),
    );
  }

  @override
  Widget selectIndicator(BuildContext context, int index, AssetEntity asset) {
    return Consumer<DefaultAssetPickerProvider>(
      builder: (context, p, _) {
        final order = p.selectedAssets.indexOf(asset) + 1;
        final selected = order > 0;
        final inner = Container(
          width: _badgeSize,
          height: _badgeSize,
          alignment: .center,
          decoration: BoxDecoration(
            shape: .circle,
            color: selected
                ? _t.colors.accent
                : _t.colors.scrim.withValues(alpha: 0.26),
            border: selected
                ? null
                : .all(
                    color: _t.colors.onMedia.withValues(alpha: 0.92),
                    width: 1.4,
                  ),
          ),
          child: selected
              ? (isSingleAssetMode
                    ? Icon(
                        LucideIcons.check,
                        size: 13,
                        color: _t.colors.onAccent,
                      )
                    : Text(
                        '$order',
                        style: _t.typography.labelSmall.emphasized.onAccent,
                        maxLines: 1,
                      ))
              : null,
        );
        return PositionedDirectional(
          top: 4,
          end: 4,
          child: Semantics(
            selected: selected,
            button: true,
            label: selected
                ? context.pickerL10n.a11yUnselect
                : context.pickerL10n.a11ySelect,
            child: MHitTarget(
              onTap: () => selectAsset(context, asset, index, selected),
              tapPadding: const .only(left: 24, bottom: 24, top: 4, right: 4),
              child: inner,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget videoIndicator(BuildContext context, AssetEntity asset) {
    return Align(
      alignment: .bottomCenter,
      child: Container(
        height: 22,
        padding: const .symmetric(horizontal: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: .bottomCenter,
            end: .topCenter,
            colors: [
              _t.colors.scrim.withValues(alpha: 0.5),
              _t.colors.scrim.withValues(alpha: 0),
            ],
          ),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.video, size: 13, color: _t.colors.onMedia),
            const Spacer(),
            Text(
              formatAssetDuration(Duration(seconds: asset.duration)),
              style: _t.typography.labelSmall.onMedia,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget backButton(BuildContext context) {
    return Padding(
      padding: const .symmetric(vertical: 4),
      child: MIconButton(
        onPressed: () => Navigator.maybeOf(context)?.maybePop(),
        tooltip: context.muiL10n.cancel,
        icon: const Icon(LucideIcons.x),
      ),
    );
  }

  @override
  Widget pathEntitySelector(BuildContext context) {
    return DragDownToDismiss(
      child: UnconstrainedBox(
        child: GestureDetector(
          onTap: () {
            if (isPermissionLimited && provider.isAssetsEmpty) {
              _manageLimited();
              return;
            }
            if (provider.currentPath == null) return;
            isSwitchingPath.value = !isSwitchingPath.value;
          },
          child: Container(
            height: appBarItemHeight,
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.5,
            ),
            padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: _t.colors.fill,
            ),
            child:
                Selector<
                  DefaultAssetPickerProvider,
                  PathWrapper<AssetPathEntity>?
                >(
                  selector: (_, p) => p.currentPath,
                  builder: (_, wrapper, child) {
                    final path = wrapper?.path;
                    final String? name;
                    if (path == null) {
                      name = isPermissionLimited
                          ? textDelegate.changeAccessibleLimitedAssets
                          : null;
                    } else if (isPermissionLimited && path.isAll) {
                      name = textDelegate.accessiblePathName;
                    } else {
                      name = pathNameBuilder?.call(path) ?? path.name;
                    }
                    return Row(
                      mainAxisSize: .min,
                      children: [
                        if (name != null)
                          Flexible(
                            child: Text(
                              name,
                              style: _t.typography.labelLarge.emphasized.text,
                              maxLines: 1,
                              overflow: .ellipsis,
                            ),
                          ),
                        child!,
                      ],
                    );
                  },
                  child: ValueListenableBuilder<bool>(
                    valueListenable: isSwitchingPath,
                    builder: (_, switching, child) => AnimatedRotation(
                      duration: switchingPathDuration,
                      turns: switching ? 0.5 : 0,
                      child: child,
                    ),
                    child: Icon(
                      LucideIcons.chevronDown,
                      size: 20,
                      color: _t.colors.textMuted,
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }

  @override
  Widget pathEntityWidget({
    required BuildContext context,
    required List<PathWrapper<AssetPathEntity>> list,
    required int index,
  }) {
    final wrapper = list[index];
    final path = wrapper.path;
    final data = wrapper.thumbnailData;
    final name = isPermissionLimited && path.isAll
        ? textDelegate.accessiblePathName
        : pathNameBuilder?.call(path) ?? path.name;
    final count = wrapper.assetCount?.toString();
    return Selector<DefaultAssetPickerProvider, PathWrapper<AssetPathEntity>?>(
      selector: (_, p) => p.currentPath,
      builder: (context, current, _) {
        final selected = current?.path == path;
        return Semantics(
          label: count == null ? name : '$name, $count',
          selected: selected,
          onTapHint: semanticsTextDelegate.sActionSwitchPathLabel,
          child: MInkWell(
            onTap: () {
              context.read<DefaultAssetPickerProvider>().switchPath(wrapper);
              isSwitchingPath.value = false;
              gridScrollController.jumpTo(0);
            },
            child: Padding(
              padding: const .symmetric(horizontal: 16, vertical: 8),
              child: Row(
                spacing: 14,
                children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: data != null
                        ? Image.memory(data, fit: .cover)
                        : ColoredBox(color: _t.colors.fill),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: name,
                        style: _t.typography.bodyLarge.text,
                        children: [
                          if (count != null)
                            TextSpan(
                              text: '  $count',
                              style: _t.typography.labelSmall.textMuted,
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ),
                  if (selected)
                    Icon(
                      LucideIcons.check,
                      color: _t.colors.accentText,
                      size: 20,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget confirmButton(BuildContext context) {
    return Consumer<DefaultAssetPickerProvider>(
      builder: (_, p, _) {
        final enabled =
            p.isSelectedNotEmpty || p.previousSelectedAssets.isNotEmpty;
        final pickerL10n = context.pickerL10n;
        return MButton(
          size: .sm,
          label: p.isSelectedNotEmpty && !isSingleAssetMode
              ? pickerL10n.doneCount(
                  count: p.selectedAssets.length,
                  max: p.maxAssets,
                )
              : pickerL10n.done,
          onPressed: enabled
              ? () => Navigator.maybeOf(context)?.maybePop(p.selectedAssets)
              : null,
        );
      },
    );
  }

  @override
  Widget accessLimitedBottomTip(BuildContext context) {
    final bottomPadding = hasBottomActions
        ? 0.0
        : MediaQuery.paddingOf(context).bottom;
    final pickerL10n = context.pickerL10n;
    return MInkWell(
      onTap: _manageLimited,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14)
            .add(EdgeInsets.only(bottom: bottomPadding)),
        height: permissionLimitedBarHeight + bottomPadding,
        color: _t.colors.fillSubtle,
        child: Row(
          spacing: 10,
          children: [
            Icon(LucideIcons.triangleAlert, size: 18, color: _t.warning),
            Expanded(
              child: Text(
                pickerL10n.limitedTip,
                style: _t.typography.bodySmall.textMuted,
              ),
            ),
            Text(
              pickerL10n.limitedManage,
              style: _t.typography.labelMedium.emphasized.accentText,
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: _t.colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

String formatAssetDuration(Duration duration) {
  String two(int n) => n.toString().padLeft(2, '0');
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
  return '$minutes:${two(seconds)}';
}
