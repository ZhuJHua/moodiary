part of 'map_page.dart';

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
          map.move(_latLng(widget.active), 16);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final source = MapTileSource.of(
      ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource)),
    );
    final key =
        ref.watch(secretKvProvider(MoodiarySecureKVs.tiandituKey)).value ?? '';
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
        tooltip: t.diary.mapSource,
        tone: .plain,
        icon: const Icon(LucideIcons.layers),
        onPressed: () => showMapSourcePicker(anchor),
      ),
    );
    if (source == null || !mapAvailable(source, key)) {
      return _MapCover(
        message: source == null
            ? t.diary.mapChooseSource
            : t.diary.mapTiandituNoKey,
        actions: [
          if (source == null)
            for (final s in MapTileSource.values)
              MButton(
                variant: .tonal,
                label: s.label,
                onPressed: () => MoodiaryKVs.mapTileSource.set(s.name),
              ),
          picker,
          if (widget.expanded)
            MButton(label: t.common.close, onPressed: widget.toggle),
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
              if (mounted) map.move(_latLng(widget.active), 16);
            },
            initialCenter: _latLng(active),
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
                  point: _latLng(active),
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
                Marker(
                  point: _latLng(active),
                  width: 220,
                  height: 24,
                  alignment: Alignment.topCenter,
                  child: IgnorePointer(
                    child: Transform.translate(
                      offset: const Offset(0, 28),
                      child: Center(
                        child: MSurface.floating(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(
                            '${active.name} · ${t.desktop.matchRadius(distance: formatDistance(context, Place.matchRadius.toDouble()))}',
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
                ),
                for (final p in places)
                  Marker(
                    point: _latLng(p),
                    width: 52,
                    height: 52,
                    child: MTooltip(
                      message: p.name,
                      child: MInkWell(
                        shape: const CircleBorder(),
                        onTap: () => widget.onSelect(p),
                        child: _FootprintPin(
                          count: stats?[p.id]?.count ?? 0,
                          color: placeIconColor(context, p.icon),
                          selected: p.id == active.id,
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
                  label: t.diary.mapFitAll,
                  icon: const Icon(LucideIcons.scan, size: 14),
                  variant: .plain,
                  onPressed: () => map.fitCamera(
                    CameraFit.coordinates(
                      coordinates: places.map(_latLng).toList(),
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
                  tooltip: widget.expanded ? t.common.close : t.diary.mapExpand,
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
