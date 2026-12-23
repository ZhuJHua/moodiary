import 'package:flutter/foundation.dart' show listEquals;
import 'package:latlong2/latlong.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'diary_edit_session.dart';

class DiaryMetadataController {
  DiaryMetadataController(this.session);
  final DiaryEditSession session;
  final fix = ValueNotifier<LatLng?>(null);
  void dispose() => fix.dispose();

  bool _autoFillTried = false;
  int _weatherRevision = 0;
  int _placeRevision = 0;
  bool get _weatherTouched => _weatherRevision != 0;
  bool get _placeTouched => _placeRevision != 0;

  void _change(void Function(EditController) update) {
    if (!session.active || !session.editing) return;
    update(session.controller);
    session.markDirty();
  }

  void changeDate(DateTime date) => _change((e) => e.changeDate(date));
  void changeTime(({int hour, int minute}) time) =>
      _change((e) => e.changeTime(time));
  void changeCategory(String? id) => _change((e) => e.changeCategory(id));
  void changeMood(DiaryMood? mood) => _change((e) => e.changeMood(mood));
  void changeWeather(DiaryWeather? value) {
    _weatherRevision++;
    _change((e) => e.changeWeather(value));
  }

  void changeTags(Diary before, List<String> ids) {
    final current = session.diary;
    if (current == null ||
        current.id != before.id ||
        !listEquals(current.tagIds, before.tagIds)) {
      return;
    }
    _change((e) => e.changeTags(ids));
  }

  void removeTag(String name) {
    final current = session.diary;
    if (current == null) return;
    final matches = tagIdsWithName(
      current.tagIds,
      session.container.read(tagsByIdProvider).value ?? const {},
      name,
    ).toSet();
    final next = current.tagIds.where((id) => !matches.contains(id)).toList();

    changeTags(current, next);
  }

  void pickPlace(String id) {
    if (!session.active) return;
    final places =
        session.container.read(orderedPlacesProvider).value ?? const <Place>[];
    if (!places.any((p) => p.id == id)) return;

    changePlace(id);
  }

  void changePlace(String? id) {
    _placeRevision++;
    _change((e) => e.changePlace(id));
  }

  void beginNewPlace() => _placeRevision++;

  Future<WeatherResult?> fetchWeather(Locale locale) async {
    final active = session.editingCheck();
    if (!active()) return null;
    final revision = ++_weatherRevision;
    bool valid() => active() && revision == _weatherRevision;
    final result = await session.controller.fetchWeather(
      locale,
      canApply: valid,
    );
    if (!valid()) return null;
    if (result.weather != null) session.markDirty();
    return result;
  }

  Future<PlaceResult?> fetchPosition(Locale locale) async {
    final active = session.editingCheck();
    if (!active()) return null;
    final revision = ++_placeRevision;
    bool valid() => active() && revision == _placeRevision;
    final result = await session.controller.fetchPosition(
      locale,
      canApply: valid,
    );
    if (!valid()) return null;
    if (result.place != null) session.markDirty();
    return result;
  }

  Future<void> locateForPlaces() async {
    final active = session.editingCheck();
    if (!active()) return;
    final located = await session.controller.locate();
    if (active() && located.coords != null) fix.value = located.coords;
  }

  Future<void> maybeAutoFill(Locale locale) async {
    final active = session.editingCheck();
    if (!active() ||
        !session.isDraft ||
        _autoFillTried ||
        session.diary == null) {
      return;
    }
    final wantPlace =
        MoodiaryKVs.autoNearestPlace.get() == true && _placeUntouched;
    final wantApi = MoodiaryKVs.autoPosition.get() == true && _placeUntouched;
    final wantWeather =
        MoodiaryKVs.autoWeather.get() == true && _weatherUntouched;
    if (!wantPlace && !wantApi && !wantWeather) return;
    final qweatherReady =
        (wantApi || wantWeather) && await qweatherCredentials() != null;
    if (!active()) return;
    if (_autoFillTried || (!wantPlace && !qweatherReady)) return;
    _autoFillTried = true;
    final notifier = session.controller;
    final located = await notifier.locate();
    final fix = located.coords;
    if (!active() || fix == null) return;
    this.fix.value = fix;
    var changed = false;
    if (wantPlace && _placeUntouched) {
      var places = session.container.read(orderedPlacesProvider).value;
      if (places == null) {
        await session.container
            .read(placeControllerProvider.future)
            .catchError((_) => const <Place>[]);
        if (!active()) return;
        places =
            session.container.read(orderedPlacesProvider).value ??
            const <Place>[];
      }
      if (_placeUntouched) {
        final hit = places.matchAt(fix.latitude, fix.longitude);
        if (hit != null) {
          notifier.changePlace(hit.id);
          changed = true;
        }
      }
    }
    if (wantApi && qweatherReady && !changed && _placeUntouched) {
      final result = await notifier.fetchPosition(
        locale,
        coords: fix,
        onlyIfUnset: true,
        canApply: () => active() && !_placeTouched,
      );
      if (!active()) return;
      if (result.place case final place?
          when session.diary?.placeId == place.id) {
        changed = true;
      }
    }
    if (wantWeather && qweatherReady && _weatherUntouched) {
      final result = await notifier.fetchWeather(
        locale,
        coords: fix,
        onlyIfUnset: true,
        canApply: () => active() && !_weatherTouched,
      );
      if (!active()) return;
      if (result.weather case final weather?
          when session.diary?.weather == weather) {
        changed = true;
      }
    }

    if (changed && (notifier.isPersisted || session.dirty)) session.markDirty();
  }

  bool get _placeUntouched => !_placeTouched && session.diary?.placeId == null;

  bool get _weatherUntouched =>
      !_weatherTouched && session.diary?.weather == null;
}
