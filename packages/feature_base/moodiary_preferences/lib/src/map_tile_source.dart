import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

enum MapTileSource {
  osm,
  tianditu;

  static MapTileSource? of(String name) => values.asNameMap()[name];

  String label(BuildContext context) => switch (this) {
    osm => 'OpenStreetMap',
    tianditu => context.l10n.diary.mapSourceTianditu,
  };
}

bool mapAvailable(MapTileSource? source, String tiandituKey) =>
    source != null && (source != .tianditu || tiandituKey.isNotEmpty);

Future<void> showMapSourcePicker(BuildContext context) async {
  final current = MapTileSource.of(MoodiaryKVs.mapTileSource.get()!);
  final picked = await MMenu.show<MapTileSource>(
    context,
    alignEnd: true,
    selected: current,
    entries: [
      for (final source in MapTileSource.values)
        MMenuEntry(value: source, label: source.label(context)),
    ],
  );
  if (picked != null) MoodiaryKVs.mapTileSource.set(picked.name);
}
