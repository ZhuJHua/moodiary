#include "location_win.h"

#include "win_utils.h"

#include <objbase.h>
#include <winrt/Windows.Devices.Geolocation.h>
#include <winrt/Windows.Foundation.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <utility>
#include <vector>

namespace moodiary_native {

namespace {

using location::ErrorOr;
using location::LocationAuthorization;
using location::LocationFix;
using winrt::Windows::Devices::Geolocation::GeolocationAccessStatus;
using winrt::Windows::Devices::Geolocation::Geolocator;
using winrt::Windows::Devices::Geolocation::Geoposition;
using winrt::Windows::Devices::Geolocation::PositionAccuracy;
using winrt::Windows::Devices::Geolocation::PositionStatus;
using winrt::Windows::Foundation::AsyncStatus;
using winrt::Windows::Foundation::IAsyncInfo;
using winrt::Windows::Foundation::IAsyncOperation;
using winrt::Windows::Foundation::TimeSpan;

struct CachedFix {
  double latitude = 0.0;
  double longitude = 0.0;
  int64_t initial_age_ms = 0;
  std::chrono::steady_clock::time_point recorded_at;
};

struct InFlightOp {
  std::mutex mutex;
  std::condition_variable cv;
  bool done = false;
  bool cancelled = false;
  AsyncStatus status = AsyncStatus::Started;
  IAsyncInfo op{nullptr};
};

void CancelOp(const IAsyncInfo& op) {
  if (!op) return;
  try {
    op.Cancel();
  } catch (...) {
  }
}

template <typename T>
bool AwaitWinRtOp(const std::shared_ptr<InFlightOp>& req,
                  const IAsyncOperation<T>& op,
                  std::chrono::milliseconds timeout) {
  bool cancelled = false;
  {
    std::lock_guard<std::mutex> lock(req->mutex);
    cancelled = req->cancelled;
    if (!cancelled) req->op = op;
  }
  if (cancelled) {
    CancelOp(op);
    return false;
  }

  try {
    op.Completed([req](const IAsyncOperation<T>&, AsyncStatus status) {
      {
        std::lock_guard<std::mutex> lock(req->mutex);
        req->status = status;
        req->done = true;
      }
      req->cv.notify_all();
    });
  } catch (...) {
    {
      std::lock_guard<std::mutex> lock(req->mutex);
      req->op = nullptr;
    }
    CancelOp(op);
    return false;
  }

  bool ok = false;
  {
    std::unique_lock<std::mutex> lock(req->mutex);
    req->cv.wait_for(lock, timeout, [&] { return req->done || req->cancelled; });
    ok = req->done && !req->cancelled && req->status == AsyncStatus::Completed;
  }
  if (!ok) CancelOp(op);

  std::lock_guard<std::mutex> lock(req->mutex);
  req->op = nullptr;
  return ok;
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

struct LocationWin::SharedState {
  std::mutex cache_mutex;
  std::optional<CachedFix> last_fix;

  std::mutex ops_mutex;
  bool shutdown = false;
  std::vector<std::weak_ptr<InFlightOp>> active_ops;

  bool IsShutdown() {
    std::lock_guard<std::mutex> lock(ops_mutex);
    return shutdown;
  }

  void StoreFix(double lat, double lon, int64_t age_ms) {
    std::lock_guard<std::mutex> lock(cache_mutex);
    last_fix = CachedFix{lat, lon, age_ms, std::chrono::steady_clock::now()};
  }

  std::optional<LocationFix> ReadFix() {
    std::lock_guard<std::mutex> lock(cache_mutex);
    if (!last_fix) return std::nullopt;
    const auto elapsed_ms =
        std::chrono::duration_cast<std::chrono::milliseconds>(
            std::chrono::steady_clock::now() - last_fix->recorded_at)
            .count();
    return LocationFix(
        last_fix->latitude, last_fix->longitude,
        last_fix->initial_age_ms + (std::max<int64_t>)(0, elapsed_ms));
  }

  bool RegisterOp(const std::shared_ptr<InFlightOp>& req) {
    std::lock_guard<std::mutex> lock(ops_mutex);
    if (shutdown) return false;
    std::erase_if(active_ops, [](const auto& w) { return w.expired(); });
    active_ops.push_back(req);
    return true;
  }

  void Shutdown() {
    std::vector<std::shared_ptr<InFlightOp>> to_cancel;
    {
      std::lock_guard<std::mutex> lock(ops_mutex);
      shutdown = true;
      for (const auto& weak : active_ops) {
        if (auto req = weak.lock()) to_cancel.push_back(std::move(req));
      }
      active_ops.clear();
    }
    // Cancel outside ops_mutex so synchronous WinRT callbacks cannot deadlock.
    for (const auto& req : to_cancel) {
      IAsyncInfo op{nullptr};
      {
        std::lock_guard<std::mutex> lock(req->mutex);
        req->cancelled = true;
        op = std::exchange(req->op, nullptr);
      }
      CancelOp(op);
      req->cv.notify_all();
    }
  }
};

LocationWin::LocationWin(std::shared_ptr<UiThreadDispatcher> dispatcher)
    : state_(std::make_shared<SharedState>()),
      dispatcher_(std::move(dispatcher)) {}

LocationWin::~LocationWin() { state_->Shutdown(); }

void LocationWin::RequestPermission(
    std::function<void(ErrorOr<LocationAuthorization> reply)> result) {
  auto req = std::make_shared<InFlightOp>();
  if (!state_->RegisterOp(req)) {
    result(LocationAuthorization::kDenied);
    return;
  }

  // Must initiate on the UI thread so Windows can display the consent prompt.
  IAsyncOperation<GeolocationAccessStatus> op{nullptr};
  try {
    op = Geolocator::RequestAccessAsync();
  } catch (...) {
    result(LocationAuthorization::kDenied);
    return;
  }

  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<SharedState> weak_state = state_;
  std::thread([req, op = std::move(op), weak_state, weak_disp,
               result = std::move(result)]() mutable {
    ScopedComInit com(COINIT_MULTITHREADED);
    LocationAuthorization auth = LocationAuthorization::kDenied;
    if (AwaitWinRtOp(req, op, std::chrono::seconds(30))) {
      try {
        auth = MapAccessStatus(op.GetResults());
      } catch (...) {
      }
    }
    // Release WinRT proxy before CoUninitialize() when ScopedComInit exits.
    op = nullptr;
    PostToUi(weak_disp, weak_state,
             [result = std::move(result), auth](SharedState& s) mutable {
               if (!s.IsShutdown()) result(auth);
             });
  }).detach();
}

void LocationWin::IsServiceEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<SharedState> weak_state = state_;
  std::thread([weak_state, weak_disp, result = std::move(result)]() mutable {
    ScopedComInit com(COINIT_MULTITHREADED);
    bool enabled = false;
    try {
      const PositionStatus status = Geolocator().LocationStatus();
      enabled = status != PositionStatus::Disabled &&
                status != PositionStatus::NotAvailable;
    } catch (...) {
    }
    PostToUi(weak_disp, weak_state,
             [result = std::move(result), enabled](SharedState& s) mutable {
               if (!s.IsShutdown()) result(enabled);
             });
  }).detach();
}

ErrorOr<std::optional<LocationFix>> LocationWin::LastKnown() {
  return state_->ReadFix();
}

void LocationWin::Current(
    bool precise, int64_t timeout_millis,
    std::function<void(ErrorOr<std::optional<LocationFix>> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::shared_ptr<SharedState> state = state_;

  std::thread([state, weak_disp, precise, timeout_millis,
               result = std::move(result)]() mutable {
    ScopedComInit com(COINIT_MULTITHREADED);
    std::optional<LocationFix> fix;

    auto req = std::make_shared<InFlightOp>();
    if (state->RegisterOp(req)) {
      try {
        Geolocator geolocator;
        geolocator.DesiredAccuracy(precise ? PositionAccuracy::High
                                           : PositionAccuracy::Default);
        if (precise) geolocator.DesiredAccuracyInMeters(100u);

        const auto max_age =
            precise
                ? std::chrono::duration_cast<TimeSpan>(std::chrono::seconds(15))
                : std::chrono::duration_cast<TimeSpan>(std::chrono::minutes(5));
        const int64_t clamped_ms =
            std::clamp<int64_t>(timeout_millis, 1000, 60000);
        const auto timeout = std::chrono::duration_cast<TimeSpan>(
            std::chrono::milliseconds(clamped_ms));

        auto op = geolocator.GetGeopositionAsync(max_age, timeout);
        if (AwaitWinRtOp(req, op, std::chrono::milliseconds(clamped_ms + 500))) {
          if (Geoposition pos = op.GetResults();
              pos && pos.Coordinate() && pos.Coordinate().Point()) {
            const auto coord = pos.Coordinate();
            const auto p = coord.Point().Position();
            if (!std::isnan(p.Latitude) && !std::isnan(p.Longitude)) {
              const int64_t age_ms = (std::max<int64_t>)(
                  0, std::chrono::duration_cast<std::chrono::milliseconds>(
                         winrt::clock::now() - coord.Timestamp())
                         .count());
              state->StoreFix(p.Latitude, p.Longitude, age_ms);
              fix.emplace(p.Latitude, p.Longitude, age_ms);
            }
          }
        }
      } catch (...) {
        fix.reset();
      }
    }

    PostToUi(weak_disp, std::weak_ptr<SharedState>(state),
             [result = std::move(result),
              fix = std::move(fix)](SharedState& s) mutable {
               if (!s.IsShutdown()) result(std::move(fix));
             });
  }).detach();
}

}  // namespace moodiary_native
