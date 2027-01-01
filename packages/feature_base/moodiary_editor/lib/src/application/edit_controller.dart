import 'package:latlong2/latlong.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_editor/src/data/geo_repository.dart';
import 'package:moodiary_editor/src/data/weather_repository.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../editor_providers.dart';

part 'edit_controller.g.dart';

enum DraftSaveResult { saved, failed }

typedef PlaceResult = ({Place? place, GeoFailure? failure});

@riverpod
class EditController extends _$EditController {
  bool _persisted = false;

  bool get isPersisted => _persisted;

  bool _wasNewDraft = false;

  Diary? _latest;

  Diary? _saved;

  Future<DraftSaveResult>? _inFlight;

  @override
  FutureOr<Diary> build(
    String? diaryId, {
    DiaryType? defaultType,
    String? defaultCategoryId,
  }) {
    final repository = ref.watch(diaryRepositoryProvider);
    _persisted = !(diaryId == null || diaryId.isEmpty);
    _wasNewDraft = !_persisted;
    if (_persisted) {
      return _loadExisting(ref, repository, diaryId!);
    }
    if (defaultType == null) {
      throw ArgumentError('新建空白日记必须显式提供 defaultType（id 为空时）');
    }
    final diary = Diary.empty(type: defaultType)
        .copyWith(categoryId: defaultCategoryId);
    return _attach(ref, diary, repository);
  }

  Future<Diary?> reloadForEditing() async {
    final current = _latest;
    if (current == null || !_persisted) return current;
    final stored = await ref
        .read(diaryRepositoryProvider)
        .getDiaryByBusinessId(current.id);
    if (!ref.mounted || stored == null) return null;
    final tombstone = await ref
        .read(tombstoneRepositoryProvider)
        .getByKey(SyncTombstone.diaryKey(current.id));
    if (!ref.mounted || tombstone != null) return null;
    if (stored.lastModified.isAfter(current.lastModified) ||
        identical(current, _saved)) {
      _saved = _latest = stored;
      state = .data(stored);
    }
    return _latest;
  }

  Future<Diary> _loadExisting(
    Ref operationRef,
    DiaryRepository repository,
    String diaryId,
  ) async {
    final stored = await repository.getDiaryByBusinessId(diaryId);
    if (stored == null) throw StateError('Diary not found: $diaryId');
    if (!operationRef.mounted) return stored;
    return _attach(operationRef, stored, repository);
  }

  Diary _attach(Ref operationRef, Diary diary, DiaryRepository repository) {
    _latest = diary;
    _saved = diary;
    final sub = repository.diaryEvents.listen((event) {
      switch (event) {
        // A sync pull upserts over an existing diary and emits DiaryCreated.
        case DiaryCreated(:final diary) || DiaryUpdated(:final diary):
          if (diary.id != _latest?.id ||
              _inFlight != null ||
              !identical(_latest, _saved)) {
            return;
          }
          _latest = diary;
          _saved = diary;
          state = .data(diary);
        case DiaryDeleted(:final id):
          if (id == _latest?.id) {
            state = .error(
              StateError('Diary not found: $id'),
              StackTrace.current,
            );
          }
      }
    });
    operationRef.onDispose(sub.cancel);
    listenSelf((_, next) {
      final value = next.value;
      if (value != null) _latest = value;
    });
    return diary;
  }

  // UTC when new, local when read back, so convert before reading fields.
  void changeDate(DateTime date) {
    state = state.whenData((current) {
      final t = current.time.toLocal();
      return current.copyWith(
        time: DateTime(
          date.year,
          date.month,
          date.day,
          t.hour,
          t.minute,
          t.second,
          t.millisecond,
          t.microsecond,
        ),
      );
    });
  }

  void changeTime(({int hour, int minute}) time) {
    state = state.whenData((current) {
      final t = current.time.toLocal();
      return current.copyWith(
        time: DateTime(t.year, t.month, t.day, time.hour, time.minute),
      );
    });
  }

  void changeContent(String content, {String? contentText}) {
    state = state.whenData(
      (current) => current.copyWith(
        content: content,
        contentText: contentText ?? content,
      ),
    );
  }

  void changeType(DiaryType type) {
    state = state.whenData((current) => current.copyWith(type: type.value));
  }

  void changeMood(DiaryMood? mood) {
    state = state.whenData((current) => current.copyWith(mood: mood));
  }

  void changeCategory(String? categoryId) {
    state = state.whenData(
      (current) => current.copyWith(categoryId: categoryId),
    );
  }

  void changeTags(List<String> tagIds) {
    state = state.whenData((current) => current.copyWith(tagIds: tagIds));
  }

  void changePlace(String? placeId) {
    state = state.whenData((current) => current.copyWith(placeId: placeId));
  }

  void changeWeather(DiaryWeather? weather) {
    state = state.whenData((current) => current.copyWith(weather: weather));
  }

  Future<CoordinatesResult> locate() =>
      ref.read(geoRepositoryProvider).currentCoordinates();

  Future<PlaceResult> fetchPosition(
    Locale locale, {
    LatLng? coords,
    bool onlyIfUnset = false,
    bool Function()? canApply,
  }) async {
    final operationRef = ref;
    try {
      final geo = await operationRef
          .read(geoRepositoryProvider)
          .getGeo(locale, coords: coords, isCurrent: canApply);
      if (!operationRef.mounted || canApply?.call() == false) {
        return (place: null, failure: null);
      }
      final name = geo.name;
      final at = geo.coords;
      if (name == null || at == null) {
        return (place: null, failure: geo.failure);
      }
      final places = operationRef.read(placeRepositoryProvider);
      var place = await places.getPlaceById(Place.idForName(name));
      if (!operationRef.mounted || canApply?.call() == false) {
        return (place: null, failure: null);
      }
      place ??= await places.getPlaceByName(name);
      if (!operationRef.mounted || canApply?.call() == false) {
        return (place: null, failure: null);
      }
      if (place == null) {
        place = Place.forName(
          name,
          latitude: at.latitude,
          longitude: at.longitude,
        );
        await places.insertAPlace(place);
      }
      if (!operationRef.mounted || canApply?.call() == false) {
        return (place: place, failure: null);
      }
      if (!onlyIfUnset || state.value?.placeId == null) changePlace(place.id);
      return (place: place, failure: null);
    } catch (_) {
      return (place: null, failure: GeoFailure.lookupFailed);
    }
  }

  Future<WeatherResult> fetchWeather(
    Locale locale, {
    LatLng? coords,
    bool onlyIfUnset = false,
    bool Function()? canApply,
  }) async {
    final operationRef = ref;
    try {
      var at = coords;
      if (at == null) {
        final located = await operationRef
            .read(geoRepositoryProvider)
            .currentCoordinates();
        at = located.coords;
        if (at == null) return (weather: null, failure: located.failure);
      }
      if (!operationRef.mounted || canApply?.call() == false) {
        return (weather: null, failure: GeoFailure.lookupFailed);
      }
      final result = await operationRef
          .read(weatherRepositoryProvider)
          .getWeather(locale: locale, coords: at, isCurrent: canApply);
      if (!operationRef.mounted || canApply?.call() == false) return result;
      final weather = result.weather;
      if (weather != null && (!onlyIfUnset || state.value?.weather == null)) {
        changeWeather(weather);
      }
      return result;
    } catch (_) {
      return (weather: null, failure: GeoFailure.lookupFailed);
    }
  }

  Future<DraftSaveResult> autoSave({
    ({String content, String contentText})? finalEdit,
  }) async {
    final operationRef = ref;
    final keepAlive = operationRef.keepAlive();
    try {
      if (finalEdit != null) {
        _latest = _latest?.copyWith(
          content: finalEdit.content,
          contentText: finalEdit.contentText,
        );
      }
      while (_inFlight != null) {
        await _inFlight;
        if (!operationRef.mounted) return .failed;
      }
      final repository = operationRef.read(diaryRepositoryProvider);
      // A microtask, so listeners don't fire while the tree is locked.
      final future = finalEdit == null
          ? _doAutoSave(operationRef, repository)
          : Future.microtask(() => _doAutoSave(operationRef, repository));
      _inFlight = future;
      try {
        return await future;
      } finally {
        if (identical(_inFlight, future)) _inFlight = null;
      }
    } finally {
      keepAlive.close();
    }
  }

  Future<DraftSaveResult> _doAutoSave(
    Ref operationRef,
    DiaryRepository repository,
  ) async {
    while (true) {
      final current = _latest;
      if (current == null) return .saved;
      if (_persisted && identical(current, _saved)) return .saved;
      final derived = withDerivedMedia(current);
      final saved = _saved;
      final rowDirty =
          !_persisted ||
          saved == null ||
          derived.copyWith(lastModified: saved.lastModified) != saved;
      final next = rowDirty ? touched(derived) : saved;
      try {
        if (_wasNewDraft && _isBlank(next)) {
          if (_persisted) {
            await repository.hardDeleteDiary(next.id);
            if (operationRef.mounted) _persisted = false;
          }
        } else if (rowDirty) {
          final indexMode = next.content == saved?.content
              ? IndexMode.skip
              : IndexMode.inline;
          if (_persisted) {
            await repository.updateADiary(newDiary: next, index: indexMode);
          } else {
            await repository.insertADiary(next);
            if (operationRef.mounted) _persisted = true;
          }
        }
        if (!operationRef.mounted) {
          return identical(_latest, current) ? .saved : .failed;
        }
        _saved = next;
        // An edit landed during the write: save again.
        if (!identical(_latest, current)) continue;
        _latest = next;
        state = .data(next);
        return .saved;
      } catch (_) {
        return .failed;
      }
    }
  }

  bool _isBlank(Diary d) =>
      d.contentText.trim().isEmpty &&
      d.imageName.isEmpty &&
      d.audioName.isEmpty &&
      d.videoName.isEmpty &&
      d.fileName.isEmpty;
}
