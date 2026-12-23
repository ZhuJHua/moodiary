import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../place/place_editor.dart';
import 'footprint_widgets.dart';
import 'map_tiles.dart';

class DesktopFootprintMap extends ConsumerStatefulWidget {
  const DesktopFootprintMap({
    super.key,
    required this.places,
    required this.active,
    required this.onSelect,
    required this.expanded,
    required this.toggle,
  });
  final List<Place> places;
  final Place active;
  final ValueChanged<Place> onSelect;
  final bool expanded;
  final VoidCallback toggle;
  @override
  ConsumerState<DesktopFootprintMap> createState() =>
      _DesktopFootprintMapState();
}

class _DesktopFootprintMapState extends ConsumerState<DesktopFootprintMap> {
  final map = MapController();
  bool failed = false;
  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(DesktopFootprintMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            mapAvailable(
              MapTileSource.of(
                ref.read(kvValueProvider(MoodiaryKVs.mapTileSource)),
              ),
              ref.read(secretKvProvider(MoodiarySecureKVs.tiandituKey)).value ??
                  '',
            )) {
          map.move(placeCoordinates(widget.active), 16);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = MapTileSource.of(
      ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource)),
    );
    final key =
        ref.watch(secretKvProvider(MoodiarySecureKVs.tiandituKey)).value ?? '';
    const markerSize = 52.0;
    const labelHeight = 24.0;
    final stats = ref.watch(placeFootprintsProvider).value;
    final active = widget.active;
    final color = placeIconColor(context, active.icon);
    final places = [
      for (final p in widget.places)
        if (p.id != active.id && stats?[p.id] != null) p,
      active,
    ];
    final picker = Builder(
      builder: (anchor) => MIconButton(
        tooltip: context.l10n.diary.mapSource,
        tone: .plain,
        icon: const Icon(LucideIcons.layers),
        onPressed: () => showMapSourcePicker(anchor),
      ),
    );
    if (source == null || !mapAvailable(source, key)) {
      return MapCover(
        message: source == null
            ? context.l10n.diary.mapChooseSource
            : context.l10n.diary.mapTiandituNoKey,
        actions: [
          if (source == null)
            for (final s in MapTileSource.values)
              MButton(
                variant: .neutral,
                label: s.label(context),
                onPressed: () => MoodiaryKVs.mapTileSource.set(s.name),
              ),
          picker,
          if (widget.expanded)
            MButton(label: context.l10n.common.close, onPressed: widget.toggle),
        ],
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: map,
          options: MapOptions(
            onMapReady: () {
              if (mounted) map.move(placeCoordinates(widget.active), 16);
            },
            initialCenter: placeCoordinates(active),
            initialZoom: 16,
            minZoom: 2,
            maxZoom: 18,
            backgroundColor: context.theme.colors.fillSubtle,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            ...mapTileLayers(
              source,
              tiandituKey: key,
              retina: MediaQuery.devicePixelRatioOf(context) > 1,
              onError: (_, _, _) {
                if (!failed && mounted) {
                  failed = true;
                  toast.error(message: l10n.diary.mapLoadFailed);
                }
              },
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: placeCoordinates(active),
                  radius: Place.matchRadius.toDouble(),
                  useRadiusInMeter: true,
                  color: color.withValues(alpha: 0.14),
                  borderColor: color,
                  borderStrokeWidth: 1,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                for (final p in places)
                  Marker(
                    point: placeCoordinates(p),
                    width: markerSize,
                    height: markerSize,
                    child: MTooltip(
                      message: p.name,
                      child: MInkWell(
                        shape: const CircleBorder(),
                        onTap: () => widget.onSelect(p),
                        child: FootprintPin(
                          count: stats?[p.id]?.count ?? 0,
                          color: placeIconColor(context, p.icon),
                          selected: p.id == active.id,
                        ),
                      ),
                    ),
                  ),
                Marker(
                  point: placeCoordinates(active),
                  width: 220,
                  height: markerSize / 2 + labelHeight,
                  alignment: Alignment.topCenter,
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: MSurface.floating(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Text(
                          '${active.name} · ${context.l10n.diary.placeMatchRadius(distance: formatDistance(context, Place.matchRadius.toDouble()))}',
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: context
                              .theme
                              .typography
                              .bodySmall
                              .emphasized
                              .text,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          right: 12,
          child: Row(
            spacing: 6,
            children: [
              MSurface.floating(
                child: MButton(
                  label: context.l10n.diary.mapFitAll,
                  icon: const Icon(LucideIcons.scan, size: 14),
                  variant: .plain,
                  onPressed: () => map.fitCamera(
                    CameraFit.coordinates(
                      coordinates: places.map(placeCoordinates).toList(),
                      padding: const EdgeInsets.all(52),
                      maxZoom: 16,
                    ),
                  ),
                ),
              ),
              MSurface.floating(child: picker),
              MSurface.floating(
                child: MIconButton(
                  tone: .plain,
                  tooltip: widget.expanded
                      ? context.l10n.common.close
                      : context.l10n.diary.mapExpand,
                  icon: Icon(
                    widget.expanded
                        ? LucideIcons.minimize
                        : LucideIcons.maximize,
                  ),
                  onPressed: widget.toggle,
                ),
              ),
            ],
          ),
        ),
        Positioned(left: 10, bottom: 10, child: MapAttribution(source: source)),
      ],
    );
  }
}
