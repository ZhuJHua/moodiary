import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:moodiary_editor/src/data/geo_repository.dart';
import 'package:moodiary_editor/src/data/model/weather.dart';
import 'package:moodiary_editor/src/data/qweather_config.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

typedef WeatherResult = ({DiaryWeather? weather, GeoFailure? failure});

class WeatherRepository {
  WeatherRepository(this._http);

  final IHttpClient _http;

  Future<WeatherResult> getWeather({
    required Locale locale,
    required LatLng coords,
    bool Function()? isCurrent,
  }) async {
    final credentials = await qweatherCredentials();
    if (credentials == null) {
      return (weather: null, failure: GeoFailure.notConfigured);
    }
    if (isCurrent?.call() == false) {
      return (weather: null, failure: GeoFailure.lookupFailed);
    }
    final res = await _http.get(
      'https://${credentials.host}/v7/weather/now',
      query: {
        'location': qweatherLocation(coords),
        'key': credentials.key,
        'lang': locale,
      },
    );
    final weather = await compute(
      WeatherResponse.fromJson,
      res.data as Map<String, dynamic>,
    );
    final now = weather.now;
    final icon = now?.icon;
    final text = now?.text;
    if (icon == null || text == null) {
      return (weather: null, failure: GeoFailure.lookupFailed);
    }
    return (
      weather: DiaryWeather(icon: icon, temp: now?.temp, text: text),
      failure: null,
    );
  }
}
