import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/picker/picker_viewer_delegate.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

typedef _Provider = AssetPickerViewerProvider<AssetEntity>;

void main() {
  testWidgets('the preview marks and confirms with readable colors', (
    tester,
  ) async {
    final asset = AssetEntity(id: 'photo', typeInt: 1, width: 10, height: 10);
    final provider = _Provider([asset], maxAssets: 3);
    final selector = DefaultAssetPickerProvider.forTest(
      maxAssets: 3,
      selectedAssets: [asset],
    );
    addTearDown(provider.dispose);
    addTearDown(selector.dispose);
    final viewer = MoodiaryPickerViewerDelegate.wrap(
      AssetPickerViewer<
        AssetEntity,
        AssetPathEntity,
        _Provider,
        DefaultAssetPickerViewerBuilderDelegate<
          _Provider,
          DefaultAssetPickerProvider
        >
      >(
        builder: DefaultAssetPickerViewerBuilderDelegate(
          currentIndex: 0,
          previewAssets: [asset],
          themeData: AssetPicker.themeData(MColors.black),
          provider: provider,
          selectedAssets: [asset],
          selectorProvider: selector,
          maxAssets: 3,
        ),
      ),
    );
    final delegate =
        (viewer as AssetPickerViewer).builder as MoodiaryPickerViewerDelegate;

    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          home: ChangeNotifierProvider<_Provider>.value(
            value: provider,
            child: Builder(
              builder: (context) => Column(
                children: [
                  delegate.selectButton(context),
                  delegate.confirmButton(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final colors = tester.element(find.byType(MSelectMark)).theme.colors;
    expect(
      tester.widget<Icon>(find.byIcon(LucideIcons.check)).color,
      colors.onAccent,
    );
    final done = find.text(l10n.picker.doneCount(count: 1, max: 3));
    expect(done, findsOneWidget);

    await tester.tap(find.byType(MSelectMark));
    await tester.pumpAndSettle();
    expect(provider.currentlySelectedAssets, isEmpty);
    expect(selector.selectedAssets, isEmpty);
    expect(find.byIcon(LucideIcons.check), findsNothing);
  });
}
