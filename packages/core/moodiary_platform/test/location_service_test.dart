import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_platform/moodiary_platform.dart';

class _FakeLocation extends LocationApi {
  _FakeLocation({
    this.serviceEnabled = true,
    this.permission = .granted,
    this.cached,
    this.fresh,
  });

  final bool serviceEnabled;
  final LocationAuthorization permission;
  final LocationFix? cached;
  final LocationFix? fresh;
  int currentCalls = 0;

  @override
  Future<bool> isServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationAuthorization> requestPermission() async => permission;

  @override
  Future<LocationFix?> lastKnown() async => cached;

  @override
  Future<LocationFix?> current(bool precise, int timeoutMillis) async {
    currentCalls++;
    return fresh;
  }
}

void main() {
  tearDown(LocationService.setApiForTesting);

  test(
    'LocationService handles permissions, freshness and fallbacks',
    () async {
      final recent = LocationFix(
        latitude: 31.23,
        longitude: 121.47,
        ageMillis: 60 * 1000,
      );
      final stale = LocationFix(
        latitude: 39.90,
        longitude: 116.40,
        ageMillis: 1800 * 1000,
      );
      final expired = LocationFix(
        latitude: 1.0,
        longitude: 2.0,
        ageMillis: 7200 * 1000,
      );
      final live = LocationFix(
        latitude: 30.27,
        longitude: 120.15,
        ageMillis: 500,
      );

      final cases = <(_FakeLocation, bool, LocationResult, int)>[
        (
          _FakeLocation(serviceEnabled: false),
          false,
          (latitude: null, longitude: null, failure: .serviceOff),
          0,
        ),
        (
          _FakeLocation(permission: .denied),
          false,
          (latitude: null, longitude: null, failure: .permissionDenied),
          0,
        ),
        (
          _FakeLocation(permission: .deniedForever),
          false,
          (latitude: null, longitude: null, failure: .permissionDeniedForever),
          0,
        ),
        (
          _FakeLocation(cached: recent, fresh: live),
          false,
          (latitude: 31.23, longitude: 121.47, failure: null),
          0,
        ),
        (
          _FakeLocation(cached: recent, fresh: live),
          true,
          (latitude: 30.27, longitude: 120.15, failure: null),
          1,
        ),
        (
          _FakeLocation(cached: stale),
          false,
          (latitude: 39.90, longitude: 116.40, failure: null),
          1,
        ),
        (
          _FakeLocation(cached: expired),
          false,
          (latitude: null, longitude: null, failure: .unavailable),
          1,
        ),
      ];

      for (final (driver, precise, expected, calls) in cases) {
        LocationService.setApiForTesting(driver);
        expect(await LocationService.current(precise: precise), expected);
        expect(driver.currentCalls, calls);
      }
    },
  );
}
