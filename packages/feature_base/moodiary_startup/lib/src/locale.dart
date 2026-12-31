import 'package:flutter/widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'locale.g.dart';

/// The app language: the stored choice, or the best match for the system's
/// preferred languages. Keeps the process-wide [AppLocaleController] in step.
@Riverpod(keepAlive: true)
AppLocale appLocale(Ref ref) {
  final binding = WidgetsBinding.instance;
  final observer = _SystemLocaleObserver(ref.invalidateSelf);
  binding.addObserver(observer);
  ref.onDispose(() => binding.removeObserver(observer));

  final language = Language.fromCode(
    ref.watch(kvValueProvider(MoodiaryKVs.language)),
  );
  final locale =
      language.locale ??
      GlobalAppLocalizations.resolve(binding.platformDispatcher.locales);
  AppLocaleController.setLocale(locale);
  return locale;
}

class _SystemLocaleObserver with WidgetsBindingObserver {
  _SystemLocaleObserver(this.onChanged);

  final VoidCallback onChanged;

  @override
  void didChangeLocales(List<Locale>? locales) => onChanged();
}
