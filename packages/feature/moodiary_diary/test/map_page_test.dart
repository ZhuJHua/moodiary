import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_diary/src/presentation/map/map_page.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';

import 'support/pump.dart';

void main() {
  testWidgets('the map and its source chooser cover the content underneath', (
    tester,
  ) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    SecureKVStore.installForTesting(MemorySecureKVStorage());
    addTearDown(SecureKVStore.resetForTesting);
    MoodiaryKVs.mapTileSource.set('');
    final date = DateTime.utc(2026);
    await tester.pumpWidget(
      muiTestApp(
        const MapPage(),
        overrides: [
          footprintsProvider.overrideWithValue(
            .data([
              (
                place: Place(
                  id: 'home',
                  name: 'Home',
                  latitude: 30,
                  longitude: 120,
                  lastModified: date,
                ),
                stat: (count: 1, first: date, last: date),
              ),
            ]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final map = find.byType(FlutterMap);
    final background = tester.element(map).theme.colors.fillSubtle;
    final cover = find
        .ancestor(
          of: find.widgetWithText(MButton, 'OpenStreetMap'),
          matching: find.byType(ColoredBox),
        )
        .first;
    expect(background.a, 1);
    expect(tester.widget<FlutterMap>(map).options.backgroundColor, background);
    expect(tester.widget<ColoredBox>(cover).color, background);
  });
}
