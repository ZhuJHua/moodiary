#include "location_win.h"

#include "win_utils.h"

#include <winrt/Windows.Devices.Geolocation.h>
#include <winrt/Windows.Foundation.h>

#include <algorithm>
#include <chrono>
#include <thread>
#include <utility>

namespace moodiary_native {

namespace {

using location::ErrorOr;
using location::LocationAuthorization;
using location::LocationFix;
using winrt::Windows::Devices::Geolocation::GeolocationAccessStatus;
using winrt::Windows::Devices::Geolocation::Geolocator;
using winrt::Windows::Devices::Geolocation::PositionAccuracy;
using winrt::Windows::Devices::Geolocation::PositionStatus;
using winrt::Windows::Foundation::AsyncStatus;
using winrt::Windows::Foundation::IAsyncOperation;
using winrt::Windows::Foundation::TimeSpan;

// Blocks an MTA thread; an operation that outlives `timeout` is cancelled.
template <typename T>
std::optional<T> Await(const IAsyncOperation<T>& op, TimeSpan timeout) {
  if (op.wait_for(timeout) == AsyncStatus::Completed) return op.GetResults();
  op.Cancel();
  return std::nullopt;
}

LocationAuthorization MapAccessStatus(GeolocationAccessStatus access) {
  switch (access) {
    case GeolocationAccessStatus::Allowed:
      return LocationAuthorization::kGranted;
    case GeolocationAccessStatus::Denied:
      return LocationAuthorization::kDeniedForever;
    default:
      return LocationAuthorization::kDenied;
  }
}

}  // namespace

LocationWin::LocationWin(std::shared_ptr<UiThreadDispatcher> dispatcher)
    : dispatcher_(std::move(dispatcher)) {}

void LocationWin::RequestPermission(
    std::function<void(ErrorOr<LocationAuthorization> reply)> result) {
  // Must initiate on the UI thread so Windows can display the consent prompt.
  IAsyncOperation<GeolocationAccessStatus> op{nullptr};
  try {
    op = Geolocator::RequestAccessAsync();
  } catch (const winrt::hresult_error&) {
    result(LocationAuthorization::kDenied);
    return;
  }

  std::thread([op = std::move(op), dispatcher = dispatcher_,
               result = std::move(result)]() mutable {
    ScopedComInit com;
    LocationAuthorization auth = LocationAuthorization::kDenied;
    try {
      if (const auto access = Await(op, std::chrono::seconds(30))) {
        auth = MapAccessStatus(*access);
      }
    } catch (const winrt::hresult_error&) {
    }
    // Release the WinRT proxy before ScopedComInit uninitializes COM.
    op = nullptr;
    dispatcher->Post([result, auth] { result(auth); });
  }).detach();
}

void LocationWin::IsServiceEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::thread([dispatcher = dispatcher_, result = std::move(result)] {
    ScopedComInit com;
    bool enabled = false;
    try {
      const PositionStatus status = Geolocator().LocationStatus();
      enabled = status != PositionStatus::Disabled &&
                status != PositionStatus::NotAvailable;
    } catch (const winrt::hresult_error&) {
    }
    dispatcher->Post([result, enabled] { result(enabled); });
  }).detach();
}

ErrorOr<std::optional<LocationFix>> LocationWin::LastKnown() {
  if (!last_fix_) return std::optional<LocationFix>();
  const auto age = std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::steady_clock::now() - last_fix_->taken_at);
  return std::optional<LocationFix>(
      LocationFix(last_fix_->latitude, last_fix_->longitude, age.count()));
}

void LocationWin::Current(
    bool precise, int64_t timeout_millis,
    std::function<void(ErrorOr<std::optional<LocationFix>> reply)> result) {
  std::thread([this, dispatcher = dispatcher_, precise, timeout_millis,
               result = std::move(result)] {
    ScopedComInit com;
    std::optional<CachedFix> fix;
    try {
      Geolocator geolocator;
      geolocator.DesiredAccuracy(precise ? PositionAccuracy::High
                                         : PositionAccuracy::Default);
      if (precise) geolocator.DesiredAccuracyInMeters(100u);

      const TimeSpan max_age =
          precise ? std::chrono::seconds(15) : std::chrono::minutes(5);
      const TimeSpan timeout = std::chrono::milliseconds(timeout_millis);
      if (const auto position =
              Await(geolocator.GetGeopositionAsync(max_age, timeout),
                    timeout + std::chrono::milliseconds(500))) {
        const auto coordinate = position->Coordinate();
        const auto point = coordinate.Point().Position();
        const TimeSpan age = std::max(
            TimeSpan::zero(), winrt::clock::now() - coordinate.Timestamp());
        fix = CachedFix{point.Latitude, point.Longitude,
                        std::chrono::steady_clock::now() - age};
      }
    } catch (const winrt::hresult_error&) {
    }
    dispatcher->Post([this, fix, result] {
      if (!fix) return result(std::optional<LocationFix>());
      last_fix_ = fix;
      result(LastKnown());
    });
  }).detach();
}

}  // namespace moodiary_native
