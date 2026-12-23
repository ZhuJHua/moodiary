import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../map/map_tiles.dart';

const List<String> kPlaceIcons = [
  'house',
  'building-2',
  'school',
  'coffee',
  'dumbbell',
  'trees',
  'hospital',
  'plane',
];

IconData placeIconOf(String? name) => switch (name) {
  'house' => LucideIcons.house,
  'building-2' => LucideIcons.building2,
  'school' => LucideIcons.school,
  'coffee' => LucideIcons.coffee,
  'dumbbell' => LucideIcons.dumbbell,
  'trees' => LucideIcons.trees,
  'hospital' => LucideIcons.hospital,
  'plane' => LucideIcons.plane,
  _ => LucideIcons.mapPin,
};

Color placeIconColor(BuildContext context, String? icon) => switch (icon) {
  'house' => kCategoryPalette[7],
  'building-2' => kCategoryPalette[5],
  'school' => kCategoryPalette[2],
  'coffee' => kCategoryPalette[9],
  'dumbbell' => kCategoryPalette[8],
  'trees' => kCategoryPalette[6],
  'hospital' => kCategoryPalette[0],
  'plane' => kCategoryPalette[4],
  _ => Color.alphaBlend(
    context.theme.colors.border,
    context.theme.colors.background,
  ),
};

class PlaceBadge extends StatelessWidget {
  final Place place;
  final double size;

  const PlaceBadge({super.key, required this.place, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final color = placeIconColor(context, place.icon);
    return MetaBadge(
      size: size,
      radius: MuiRadius.forHeight(size),
      background: color,
      foreground: onCategoryColor(color),
      icon: placeIconOf(place.icon),
    );
  }
}

class PlaceMarker extends StatelessWidget {
  final Place place;
  final double size;
  final bool selected;

  const PlaceMarker({
    super.key,
    required this.place,
    this.size = 26,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final color = placeIconColor(context, place.icon);
    return AnimatedContainer(
      duration: context.theme.motion.enter,
      curve: context.theme.motion.emphasized,
      padding: .all(selected ? 5 : 0),
      decoration: BoxDecoration(
        shape: .circle,
        color: color.withValues(alpha: selected ? 0.24 : 0),
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: .circle,
          border: .all(color: theme.colors.onMedia, width: selected ? 3 : 2),
          boxShadow: theme.elevations.high,
        ),
        child: Icon(
          placeIconOf(place.icon),
          size: size * 0.5,
          color: onCategoryColor(color),
        ),
      ),
    );
  }
}

String placeCountLabel(BuildContext context, int count) => count > 0
    ? context.l10n.diary.placeDiaryCount(count: count)
    : context.l10n.diary.placeNoDiary;

String formatDistance(BuildContext context, double meters) {
  if (meters < 1000) {
    return context.l10n.diary.placeDistanceMeters(meters: meters.round());
  }
  return context.l10n.diary.placeDistanceKilometers(
    km: (meters / 1000).toStringAsFixed(1),
  );
}

Future<Place?> showPlaceEditor(
  BuildContext context,
  WidgetRef ref, {
  Place? existing,
  double? latitude,
  double? longitude,
  String? initialName,
}) async {
  final draft = _PlaceDraft(
    name: existing?.name ?? initialName ?? '',
    icon: existing?.icon ?? kPlaceIcons.first,
    latitude: existing?.latitude ?? latitude,
    longitude: existing?.longitude ?? longitude,
  );
  final confirmed = await MSheet.show<bool>(
    context,
    width: 520,
    builder: (_) => _PlaceEditorSheet(
      draft: draft,
      existing: existing,
      manual: context.theme.density.mode == .pointer,
    ),
  );
  if (confirmed != true || !context.mounted) return null;

  final lat = draft.latitude;
  final lon = draft.longitude;
  if (lat == null || lon == null) return null;
  final place = existing == null
      ? Place.create(
          name: draft.name.trim(),
          latitude: lat,
          longitude: lon,
          icon: draft.icon,
        )
      : existing.copyWith(
          name: draft.name.trim(),
          latitude: lat,
          longitude: lon,
          icon: draft.icon,
          lastModified: DateTime.timestamp(),
        );
  try {
    await ref.read(placeRepositoryProvider).insertAPlace(place);
  } catch (e, s) {
    logger.e('save place failed', error: e, stackTrace: s);
    if (context.mounted) toast.error(message: l10n.diary.placeSaveFailed);
    return null;
  }
  return place;
}

const double _kEditorZoom = 16;

class _PlaceDraft {
  String name;
  String icon;
  double? latitude;
  double? longitude;

  bool relocate = false;

  _PlaceDraft({
    required this.name,
    required this.icon,
    required this.latitude,
    required this.longitude,
  });
}

class _PlaceEditorSheet extends ConsumerStatefulWidget {
  final _PlaceDraft draft;
  final Place? existing;

  final bool manual;
  const _PlaceEditorSheet({
    required this.manual,
    required this.draft,
    required this.existing,
  });

  @override
  ConsumerState<_PlaceEditorSheet> createState() => _PlaceEditorSheetState();
}

class _PlaceEditorSheetState extends ConsumerState<_PlaceEditorSheet> {
  late final _controller = TextEditingController(text: widget.draft.name);
  final _map = MapController();

  bool _edited = false;
  bool _locating = false;
  bool _mapReady = false;

  _PlaceDraft get _draft => widget.draft;

  @override
  void initState() {
    super.initState();
    if (_draft.latitude == null && !widget.manual) {
      _locating = true;
      _fetchLocation();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<bool> _locate() {
    setState(() => _locating = true);
    return _fetchLocation();
  }

  Future<bool> _fetchLocation() async {
    final result = await LocationService.current(precise: true);
    if (!mounted) return false;
    final failure = result.failure;
    setState(() {
      _locating = false;
      if (failure == null) {
        _draft.latitude = result.latitude;
        _draft.longitude = result.longitude;
      }
    });
    if (failure != null) {
      toast.error(message: _failureMessage(failure));
      return false;
    }
    _moveMap();
    return true;
  }

  void _moveMap() {
    final lat = _draft.latitude;
    final lon = _draft.longitude;
    if (!_mapReady || lat == null || lon == null) return;
    _map.move(LatLng(lat, lon), math.max(_map.camera.zoom, _kEditorZoom));
  }

  void _onMapReady() {
    _mapReady = true;
    _moveMap();
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!hasGesture) return;
    _draft.latitude = camera.center.latitude;
    _draft.longitude = camera.center.longitude;
    if (widget.manual) setState(() {});
  }

  String get _coordinates => _draft.latitude == null
      ? ''
      : '${_draft.latitude!.toStringAsFixed(6)}, ${_draft.longitude!.toStringAsFixed(6)}';

  Future<void> _enterCoordinates() async {
    LatLng? parse(String input) {
      final parts = input.replaceAll('，', ',').split(',');
      if (parts.length != 2) return null;
      final lat = double.tryParse(parts.first.trim());
      final lon = double.tryParse(parts.last.trim());
      if (lat == null ||
          lon == null ||
          !(lat.abs() <= 90 && lon.abs() <= 180)) {
        return null;
      }
      return LatLng(lat, lon);
    }

    final value = await MAlert.prompt(
      context,
      title: context.l10n.diary.placeCoordinates,
      initialValue: _coordinates,
      hintText: context.l10n.diary.placeCoordinateHint,
      validator: (v) =>
          parse(v) == null ? context.l10n.diary.placeInvalidCoordinates : null,
    );
    if (!mounted || value == null) return;
    final point = parse(value)!;
    setState(() {
      _draft.latitude = point.latitude;
      _draft.longitude = point.longitude;
      _draft.relocate = false;
    });
    _moveMap();
  }

  Future<bool> _submit() async {
    if (_draft.name.trim().isEmpty) {
      setState(() => _edited = true);
      return false;
    }
    if (widget.manual && _draft.latitude == null) {
      await _enterCoordinates();
      return false;
    }
    if (_draft.latitude != null && !_draft.relocate) return true;
    return _locate();
  }

  String _failureMessage(LocationFailure failure) => switch (failure) {
    LocationFailure.permissionDenied => l10n.diary.positionPermissionDenied,
    LocationFailure.permissionDeniedForever =>
      l10n.diary.positionPermissionForever,
    LocationFailure.serviceOff => l10n.diary.positionServiceOff,
    LocationFailure.unavailable => l10n.diary.positionFailed,
  };

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final source = MapTileSource.of(MoodiaryKVs.mapTileSource.get()!);
    final tiandituKey =
        ref.watch(secretKvProvider(MoodiarySecureKVs.tiandituKey)).value ?? '';
    final showMap = mapAvailable(source, tiandituKey);
    final others = <Place>[
      for (final p in ref.watch(placeControllerProvider).value ?? const [])
        if (p.id != widget.existing?.id) p,
    ];

    return MSheetScaffold<bool>(
      icon: LucideIcons.mapPin,
      title: widget.existing == null
          ? context.l10n.diary.placeCreateTitle
          : context.l10n.diary.placeEditTitle,
      actions: [
        MAction(label: context.l10n.common.cancel, role: .cancel, value: false),
        MAction(
          label: context.l10n.common.save,
          role: .confirm,
          value: true,
          isPrimary: true,
          busy: _locating,
          onSubmit: _submit,
        ),
      ],
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .start,
        children: [
          if (showMap) ...[
            _buildMap(source!, tiandituKey, others),
            const SizedBox(height: 4),
            MapAttribution(source: source, overlay: false),
            const SizedBox(height: 16),
          ],
          MField(
            controller: _controller,
            autofocus: !showMap,
            textInputAction: .done,
            onChanged: (value) => setState(() {
              _edited = true;
              _draft.name = value;
            }),
            label: context.l10n.diary.placeNameLabel,
            showClear: false,
            errorText: _edited && _draft.name.trim().isEmpty
                ? context.l10n.diary.placeNameEmpty
                : null,
          ),
          const SizedBox(height: 16),
          if (widget.manual) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _coordinates.isEmpty
                        ? context.l10n.diary.placeCoordinateHint
                        : _coordinates,
                    style: theme.typography.bodySmall.textMuted.tabular,
                  ),
                ),
                MButton(
                  label: context.l10n.diary.placeEnterCoordinates,
                  variant: .neutral,
                  onPressed: _locating ? null : _enterCoordinates,
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(
            context.l10n.diary.placeIconLabel,
            style: theme.typography.labelMedium.textMuted,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in kPlaceIcons)
                _IconTile(
                  name: name,
                  selected: _draft.icon == name,
                  onTap: () => setState(() => _draft.icon = name),
                ),
            ],
          ),
          if (!widget.manual && !showMap && widget.existing != null) ...[
            const SizedBox(height: 12),
            MSwitchField(
              label: context.l10n.diary.placeRelocate,
              value: _draft.relocate,
              onChanged: (v) => setState(() => _draft.relocate = v),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMap(
    MapTileSource source,
    String tiandituKey,
    List<Place> others,
  ) {
    final theme = context.theme;
    final lat = _draft.latitude;
    final lon = _draft.longitude;
    return SizedBox(
      height: 200,
      child: MClip(
        borderRadius: theme.containerBorderRadius(.group),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: lat != null && lon != null
                    ? LatLng(lat, lon)
                    : const LatLng(35, 105),
                initialZoom: lat != null ? _kEditorZoom : 3,
                minZoom: 3,
                maxZoom: 18,
                backgroundColor: theme.colors.fillSubtle,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: _onMapReady,
                onPositionChanged: _onPositionChanged,
              ),
              children: [
                ...mapTileLayers(
                  source,
                  tiandituKey: tiandituKey,
                  retina: MediaQuery.devicePixelRatioOf(context) > 1,
                ),
                CircleLayer(
                  circles: [
                    for (final p in others)
                      CircleMarker(
                        point: LatLng(p.latitude, p.longitude),
                        radius: Place.matchRadius.toDouble(),
                        useRadiusInMeter: true,
                        color: placeIconColor(
                          context,
                          p.icon,
                        ).withValues(alpha: 0.14),
                        borderColor: placeIconColor(
                          context,
                          p.icon,
                        ).withValues(alpha: 0.55),
                        borderStrokeWidth: 1.5,
                      ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    for (final p in others)
                      Marker(
                        point: LatLng(p.latitude, p.longitude),
                        width: 26,
                        height: 26,
                        child: PlaceMarker(place: p),
                      ),
                  ],
                ),
              ],
            ),
            IgnorePointer(
              child: Center(
                child: Transform.translate(
                  offset: const Offset(0, -16),
                  child: Icon(
                    LucideIcons.mapPin,
                    size: 36,
                    color: placeIconColor(context, _draft.icon),
                    shadows: theme.elevations.high,
                  ),
                ),
              ),
            ),
            if (_locating)
              Positioned.fill(
                child: ColoredBox(
                  color: theme.colors.overlay,
                  child: Column(
                    mainAxisAlignment: .center,
                    children: [
                      const MSpinner(size: MSpinner.lg),
                      const SizedBox(height: 10),
                      Text(
                        context.l10n.diary.positionLocating,
                        style: theme.typography.labelMedium.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            if (!widget.manual)
              Positioned(
                right: 8,
                bottom: 8,
                child: MCircleButton(
                  tone: .overlay,
                  elevated: true,
                  size: 36,
                  tooltip: context.l10n.diary.placeRelocate,
                  icon: const Icon(LucideIcons.locateFixed),
                  onPressed: _locating ? null : _locate,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  final String name;
  final bool selected;
  final VoidCallback onTap;

  const _IconTile({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final color = placeIconColor(context, name);
    final radius = BorderRadius.circular(MuiRadius.forHeight(40));
    return MInkWell(
      onTap: onTap,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: context.theme.motion.enter,
        curve: context.theme.motion.emphasized,
        width: 40,
        height: 40,
        decoration: MuiShape.decoration(
          color: selected ? color : colors.fill,
          borderRadius: radius,
        ),
        child: Icon(
          placeIconOf(name),
          size: 20,
          color: selected ? onCategoryColor(color) : colors.textMuted,
        ),
      ),
    );
  }
}
