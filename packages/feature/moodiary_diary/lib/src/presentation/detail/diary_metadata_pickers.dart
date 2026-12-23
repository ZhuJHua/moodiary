import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../place/place_editor.dart';
import 'diary_metadata_controller.dart';

class DiaryMetadataPickers {
  const DiaryMetadataPickers(this.context, this.ref, this.metadata);
  final BuildContext context;
  final WidgetRef ref;
  final DiaryMetadataController metadata;

  Future<void> pickDate(Diary current, BuildContext anchor) async {
    final active = metadata.session.editingCheck();
    final picked = await metadata.session.editor.withInputSuspended(() async {
      if (!context.mounted) return null;
      return MDatePicker.show(
        context,
        anchor: anchor.mounted ? .widget(anchor) : null,
        initial: current.time.toLocal(),
        first: DateTime(1949, 10, 1),
        last: .now(),
      );
    });
    if (picked == null || !context.mounted || !active()) return;
    metadata.changeDate(picked);
  }

  Future<void> pickTime(Diary current, BuildContext anchor) async {
    final active = metadata.session.editingCheck();
    final picked = await metadata.session.editor.withInputSuspended(() async {
      if (!context.mounted) return null;
      return MTimePicker.show(
        context,
        anchor: anchor.mounted ? .widget(anchor) : null,
        hour: current.time.toLocal().hour,
        minute: current.time.toLocal().minute,
      );
    });
    if (picked == null || !context.mounted || !active()) return;
    metadata.changeTime(picked);
  }

  Future<void> pickCategory(Diary current) async {
    final active = metadata.session.editingCheck();
    final (picked, category) = await metadata.session.editor.withInputSuspended(
      () => CategoryPickerSheet.show(
        context: context,
        currentCategoryId: current.categoryId,
      ),
    );
    if (!picked || !context.mounted || !active()) return;
    metadata.changeCategory(category?.id);
  }

  Future<void> addTag() async {
    final active = metadata.session.editingCheck();
    final before = metadata.session.diary;
    if (before == null) return;
    final ids = await metadata.session.editor.withInputSuspended(
      () => TagPickerSheet.show(context, tagIds: before.tagIds),
    );
    if (ids == null || !context.mounted || !active()) return;

    metadata.changeTags(before, ids);
  }

  void changeWeather(String code) {
    final option = ManualWeather.fromCode(code);
    if (option == null) return;

    metadata.changeWeather(
      DiaryWeather(icon: option.code, text: option.label(context)),
    );
  }

  Future<void> fetchWeather() async {
    final result = await metadata.fetchWeather(Localizations.localeOf(context));
    if (result == null || !context.mounted) return;
    final weather = result.weather;
    if (weather == null) {
      toast.error(message: _geoFailureMessage(result.failure, weather: true));
      return;
    }
    toast.success(
      message: l10n.diary.weatherFetched(weather: weather.displayText),
    );
  }

  Future<void> fetchPosition() async {
    final result = await metadata.fetchPosition(
      Localizations.localeOf(context),
    );
    if (result == null || !context.mounted) return;
    if (result.place == null) {
      toast.error(message: _geoFailureMessage(result.failure));
      return;
    }
  }

  Future<void> newPlace() async {
    final active = metadata.session.editingCheck();
    metadata.beginNewPlace();
    final fix = metadata.fix.value;
    final saved = await metadata.session.editor.withInputSuspended(
      () => showPlaceEditor(
        context,
        ref,
        latitude: fix?.latitude,
        longitude: fix?.longitude,
      ),
    );
    if (saved == null || !context.mounted || !active()) return;
    metadata.changePlace(saved.id);
  }

  String _geoFailureMessage(GeoFailure? failure, {bool weather = false}) =>
      switch (failure) {
        .notConfigured => l10n.diary.qweatherNotConfigured,
        .permissionDenied => l10n.diary.positionPermissionDenied,
        .permissionDeniedForever => l10n.diary.positionPermissionForever,
        .serviceOff => l10n.diary.positionServiceOff,
        _ => weather ? l10n.diary.weatherFailed : l10n.diary.positionFailed,
      };
}

bool watchQweatherReady(WidgetRef ref) {
  final host = normalizeQweatherHost(
    ref.watch(kvValueOrProvider(MoodiaryKVs.qweatherApiHost, '')),
  );
  final key = ref
      .watch(secretKvProvider(MoodiarySecureKVs.qweatherKey))
      .value
      ?.trim();
  return host.isNotEmpty && (key?.isNotEmpty ?? false);
}
