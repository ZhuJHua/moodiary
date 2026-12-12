import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/picker/asset_picker.dart';
import 'package:moodiary_mobile/app/picker/picker_delegate.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart'
    show AssetPicker, DefaultAssetPickerProvider;

class _PhotoLibrary extends PhotoManagerPlugin {
  final permissionTypes = <RequestType>[];
  final queryTypes = <RequestType>[];
  final managedTypes = <RequestType>[];

  @override
  Future<PermissionState> requestPermissionExtend(
    PermissionRequestOption requestOption,
  ) async {
    permissionTypes.add(requestOption.androidPermission.type);
    return PermissionState.limited;
  }

  @override
  Future<List<AssetPathEntity>> getAssetPathList({
    bool hasAll = true,
    bool onlyAll = false,
    RequestType type = RequestType.common,
    PMFilter? filterOption,
    required PMPathFilter pathFilterOption,
  }) async {
    queryTypes.add(type);
    return [];
  }

  @override
  Future<void> presentLimited(RequestType type) async {
    managedTypes.add(type);
  }

  @override
  Future<bool> notifyChange({required bool start}) async => true;
}

void main() {
  late _PhotoLibrary library;

  setUp(() async {
    library = _PhotoLibrary();
    PhotoManager.withPlugin(library);
    await LocaleSettings.setLocale(AppLocale.en);
  });

  tearDown(() {
    PhotoManager.withPlugin(PhotoManagerPlugin());
  });

  for (final maximum in [1, 3]) {
    testWidgets('confirm returns current selection with limit $maximum', (
      tester,
    ) async {
      final asset = AssetEntity(id: 'photo', typeInt: 1, width: 10, height: 10);
      final previous = maximum > 1;
      final provider = DefaultAssetPickerProvider.forTest(
        maxAssets: maximum,
        selectedAssets: [if (previous) asset],
      );
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        TranslationProvider(child: const MuiTestApp(home: Text('home'))),
      );
      final home = tester.element(find.text('home'));
      final delegate = MoodiaryPickerDelegate(
        provider: provider,
        initialPermission: .authorized,
        mui: home.theme,
        recentLabel: 'Recent',
      );
      final result = Navigator.of(home).push<List<AssetEntity>>(
        MPageRoute(
          builder: (context) => ChangeNotifierProvider.value(
            value: provider,
            child: delegate.confirmButton(context),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final done = find.widgetWithText(MButton, l10n.picker.done);
      if (previous) {
        expect(
          find.text(l10n.picker.doneCount(count: 1, max: maximum)),
          findsOneWidget,
        );
        provider.unSelectAsset(asset);
      } else {
        expect(tester.widget<MButton>(done).onPressed, isNull);
        provider.selectAsset(asset);
      }
      await tester.pump();
      expect(tester.widget<MButton>(done).onPressed, isNotNull);
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(await result, [if (!previous) asset]);
    });
  }

  for (final type in [RequestType.image, RequestType.video]) {
    testWidgets('$type requests visual media access and filters by type', (
      tester,
    ) async {
      final skin = buildMuiTheme(
        brightness: .dark,
        accent: MuiAccent.blue,
        platform: .android,
      );
      await tester.pumpWidget(
        TranslationProvider(
          child: MuiTestApp(
            locale: const Locale('en'),
            theme: skin,
            home: MScaffold(
              body: Builder(
                builder: (context) => MButton(
                  variant: .plain,
                  onPressed: () async {
                    if (type == RequestType.video) {
                      await MAssetPicker.pickVideo(context);
                    } else {
                      await MAssetPicker.pickImages(context);
                    }
                  },
                  label: 'Open',
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(library.permissionTypes, [RequestType.common]);
      expect(library.queryTypes, isNotEmpty);
      expect(library.queryTypes, everyElement(type));
      expect(
        find.text(
          type == RequestType.video
              ? l10n.picker.limitedEmptyVideos
              : l10n.picker.limitedEmptyImages,
        ),
        findsOneWidget,
      );
      final manage = find.widgetWithText(MButton, l10n.picker.limitedManage);
      expect(manage.hitTestable(), findsOneWidget);
      final delegate =
          (tester.widget(
                find.byWidgetPredicate((w) => w is AssetPicker),
              ) as AssetPicker).builder
              as MoodiaryPickerDelegate;
      final colors = delegate.theme.colorScheme;
      expect(colors.primary, skin.colors.accent);
      expect(colors.surface, skin.colors.background);
      expect(colors.brightness, skin.brightness);
      final canvas = Color.alphaBlend(skin.colors.fill, skin.colors.background);
      expect(delegate.theme.canvasColor, canvas);
      expect(delegate.theme.bottomAppBarTheme.color, canvas);
      expect(delegate.theme.focusColor, skin.colors.fillHover);
      expect(delegate.theme.platform, skin.platform);
      await tester.tap(manage);
      await tester.pumpAndSettle();
      expect(library.managedTypes, [type]);

      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
    });
  }
}
