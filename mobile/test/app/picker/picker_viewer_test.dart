import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/picker/picker_delegate.dart';
import 'package:moodiary_mobile/app/picker/picker_scope.dart';
import 'package:moodiary_mobile/app/picker/picker_viewer_delegate.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

typedef _Provider = AssetPickerViewerProvider<AssetEntity>;

void main() {
  testWidgets('rebuilding the preview route preserves the delegate and page', (
    tester,
  ) async {
    final assets = [
      for (final id in ['first', 'second'])
        AssetEntity(id: id, typeInt: 0, width: 0, height: 0),
    ];
    final selector = DefaultAssetPickerProvider.forTest(maxAssets: 3)
      ..currentAssets = assets;
    addTearDown(selector.dispose);
    Widget app() => TranslationProvider(
      child: MuiTestApp(
        home: Navigator(
          onGenerateRoute: (_) => MPageRoute<void>(
            builder: (_) => ChangeNotifierProvider.value(
              value: selector,
              child: const Text('picker'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    final home = tester.element(find.text('picker'));
    final picker = MoodiaryPickerDelegate(
      provider: selector,
      initialPermission: .authorized,
      mui: home.theme,
      recentLabel: 'Recent',
    );
    final opened = picker.viewAsset(home, 0, assets.first);
    await tester.pumpAndSettle();
    final scope = find.byType(PickerScope);
    final originalScope = tester.widget<PickerScope>(scope);
    MoodiaryPickerViewerDelegate delegate() =>
        (tester.widget<PickerScope>(scope).child as AssetPickerViewer).builder
            as MoodiaryPickerViewerDelegate;
    final original = delegate();
    original.pageController.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(original.currentAsset, assets.last);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(tester.widget<PickerScope>(scope), isNot(same(originalScope)));
    expect(delegate(), same(original));
    expect(delegate().currentAsset, assets.last);
    Navigator.of(tester.element(scope)).pop();
    await tester.pumpAndSettle();
    await opened;
  });

  testWidgets(
    'the preview shows the selection and toggles it with Tab and Space',
    (tester) async {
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

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.byType(MSelectMark))).hasPrimaryFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(provider.currentlySelectedAssets, isEmpty);
      expect(selector.selectedAssets, isEmpty);
      expect(find.byIcon(LucideIcons.check), findsNothing);
      final corner =
          tester.getTopLeft(find.byType(MSelectMark)) - const Offset(10, 10);
      await tester.tapAt(corner);
      await tester.pumpAndSettle();
      expect(selector.selectedAssets, [asset]);
    },
  );

  testWidgets(
    'unselecting all previewed selected assets disables Done and never pops deselected assets',
    (tester) async {
      final first = AssetEntity(id: 'first', typeInt: 1, width: 10, height: 10);
      final second = AssetEntity(
        id: 'second',
        typeInt: 1,
        width: 10,
        height: 10,
      );
      final selected = [first, second];
      final provider = _Provider(selected, maxAssets: 3);
      final selector = DefaultAssetPickerProvider.forTest(
        maxAssets: 3,
        selectedAssets: selected,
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
            previewAssets: selected,
            themeData: AssetPicker.themeData(MColors.black),
            provider: provider,
            selectedAssets: selected,
            selectorProvider: selector,
            maxAssets: 3,
          ),
        ),
      );
      final delegate =
          (viewer as AssetPickerViewer).builder as MoodiaryPickerViewerDelegate;

      List<AssetEntity>? popped;
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            navigatorKey: navigatorKey,
            home: const SizedBox.shrink(),
          ),
        ),
      );
      final route = navigatorKey.currentState!.push<List<AssetEntity>>(
        MPageRoute(
          builder: (_) => ChangeNotifierProvider<_Provider>.value(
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
      );
      unawaited(route.then((value) => popped = value));
      await tester.pumpAndSettle();

      MButton doneButton() => tester.widget<MButton>(find.byType(MButton));
      final viewerContext = tester.element(find.byType(MButton));
      expect(doneButton().onPressed, isNotNull);

      await delegate.onChangingSelected(viewerContext, first, true);
      await delegate.onChangingSelected(viewerContext, second, true);
      await tester.pumpAndSettle();

      // When previewing selected assets (`selectedAssets == previewAssets`),
      // the upstream delegate keeps the initial `selectedAssets` list intact.
      expect(selected, [first, second]);
      expect(provider.currentlySelectedAssets, isEmpty);
      expect(doneButton().onPressed, isNull);

      await tester.tap(find.byType(MButton), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(popped, isNull);

      await delegate.onChangingSelected(viewerContext, second, false);
      await tester.pumpAndSettle();
      expect(doneButton().onPressed, isNotNull);

      await tester.tap(find.byType(MButton));
      await tester.pumpAndSettle();
      expect(await route, [second]);
    },
  );

  testWidgets('preview without selectedAssets confirms the current asset', (
    tester,
  ) async {
    final asset = AssetEntity(id: 'only', typeInt: 1, width: 10, height: 10);
    final provider = _Provider([], maxAssets: 1);
    addTearDown(provider.dispose);
    final delegate = MoodiaryPickerViewerDelegate(
      currentIndex: 0,
      previewAssets: [asset],
      themeData: AssetPicker.themeData(MColors.black),
      provider: provider,
      maxAssets: 1,
    );
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MuiTestApp(
          navigatorKey: navigatorKey,
          home: const SizedBox.shrink(),
        ),
      ),
    );
    final route = navigatorKey.currentState!.push<List<AssetEntity>>(
      MPageRoute(
        builder: (_) => ChangeNotifierProvider<_Provider>.value(
          value: provider,
          child: Builder(builder: delegate.confirmButton),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MButton));
    await tester.pumpAndSettle();
    expect(await route, [asset]);
  });
}
