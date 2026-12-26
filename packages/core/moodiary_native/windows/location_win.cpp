#include "location_win.h"

#include "win_utils.h"

#include <winrt/Windows.Devices.Geolocation.h>
#include <winrt/Windows.Foundation.h>

#include <algorithm>
#include <atomic>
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
using winrt::Windows::Foundation::IAsyncOperation;

class ScopedWinRtMta {
 public:
  ScopedWinRtMta() {
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      initialized_ = true;
    } catch (const winrt::hresult_error&) {
      // Thread already initialized in another apartment.
    }
  }

  ~ScopedWinRtMta() {
    if (initialized_) {
      winrt::uninit_apartment();
    }
  }

  ScopedWinRtMta(const ScopedWinRtMta&) = delete;
  ScopedWinRtMta& operator=(const ScopedWinRtMta&) = delete;

 private:
  bool initialized_ = false;
};

struct CachedFix {
  double latitude = 0.0;
  double longitude = 0.0;
  int64_t initial_age_ms = 0;
  std::chrono::steady_clock::time_point recorded_at;
};

struct InFlightRequest {
  std::mutex mutex;
  std::condition_variable cv;
  bool done = false;
  bool cancelled = false;
  AsyncStatus status = AsyncStatus::Started;
  IAsyncOperation<Geoposition> op{nullptr};
};

struct InFlightPermissionRequest {
  std::mutex mutex;
  std::condition_variable cv;
  bool done = false;
  bool cancelled = false;
  std::atomic<bool> replied{false};
  IAsyncOperation<GeolocationAccessStatus> op{nullptr};
};

LocationAuthorization MapAccessStatus(GeolocationAccessStatus access) {
  switch (access) {
    case GeolocationAccessStatus::Allowed:
      return LocationAuthorization::kGranted;
    case GeolocationAccessStatus::Denied:
      return LocationAuthorization::kDeniedForever;
    case GeolocationAccessStatus::Unspecified:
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
  std::vector<std::weak_ptr<InFlightRequest>> active_ops;
  std::vector<std::weak_ptr<InFlightPermissionRequest>> active_perm_ops;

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
    if (!last_fix.has_value()) {
      return std::nullopt;
    }
    const auto elapsed_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                                std::chrono::steady_clock::now() -
                                last_fix->recorded_at)
                                .count();
    const int64_t total_age =
        last_fix->initial_age_ms + (elapsed_ms > 0 ? elapsed_ms : 0);
    return LocationFix(last_fix->latitude, last_fix->longitude, total_age);
  }

  bool RegisterOp(const std::shared_ptr<InFlightRequest>& req) {
    std::lock_guard<std::mutex> lock(ops_mutex);
    if (shutdown) {
      return false;
    }
    active_ops.erase(
        std::remove_if(active_ops.begin(), active_ops.end(),
                       [](const std::weak_ptr<InFlightRequest>& w) {
                         return w.expired();
                       }),
        active_ops.end());
    active_ops.push_back(req);
    return true;
  }

  bool RegisterPermOp(const std::shared_ptr<InFlightPermissionRequest>& req) {
    std::lock_guard<std::mutex> lock(ops_mutex);
    if (shutdown) {
      return false;
    }
    active_perm_ops.erase(
        std::remove_if(active_perm_ops.begin(), active_perm_ops.end(),
                       [](const std::weak_ptr<InFlightPermissionRequest>& w) {
                         return w.expired();
                       }),
        active_perm_ops.end());
    active_perm_ops.push_back(req);
    return true;
  }

  void Shutdown() {
    std::vector<std::shared_ptr<InFlightRequest>> to_cancel;
    std::vector<std::shared_ptr<InFlightPermissionRequest>> perm_to_cancel;
    {
      std::lock_guard<std::mutex> lock(ops_mutex);
      shutdown = true;
      for (const auto& weak : active_ops) {
        if (auto req = weak.lock()) {
          to_cancel.push_back(std::move(req));
        }
      }
      active_ops.clear();
      for (const auto& weak : active_perm_ops) {
        if (auto req = weak.lock()) {
          perm_to_cancel.push_back(std::move(req));
        }
      }
      active_perm_ops.clear();
    }
    for (const auto& req : to_cancel) {
      IAsyncOperation<Geoposition> op{nullptr};
      {
        std::lock_guard<std::mutex> lock(req->mutex);
        req->cancelled = true;
        op = req->op;
      }
      if (op != nullptr) {
        try {
          op.Cancel();
        } catch (...) {
        }
      }
      req->cv.notify_all();
    }
    for (const auto& req : perm_to_cancel) {
      IAsyncOperation<GeolocationAccessStatus> op{nullptr};
      {
        std::lock_guard<std::mutex> lock(req->mutex);
        req->cancelled = true;
        op = req->op;
        req->op = nullptr;
      }
      if (op != nullptr) {
        try {
          op.Cancel();
        } catch (...) {
        }
      }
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
  auto req = std::make_shared<InFlightPermissionRequest>();
  if (!state_->RegisterPermOp(req)) {
    result(LocationAuthorization::kDenied);
    return;
  }

  // Must initiate RequestAccessAsync() on the UI thread so Windows can
  // display the location consent prompt when required.
  IAsyncOperation<GeolocationAccessStatus> op{nullptr};
  try {
    op = Geolocator::RequestAccessAsync();
  } catch (...) {
    result(LocationAuthorization::kDenied);
    return;
  }

  {
    std::lock_guard<std::mutex> lock(req->mutex);
    if (req->cancelled) {
      try {
        op.Cancel();
      } catch (...) {
      }
      return;
    }
    req->op = op;
  }

  auto shared_result =
      std::make_shared<std::function<void(ErrorOr<LocationAuthorization>)>>(
          std::move(result));
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<SharedState> state = state_;

  auto finish = [req, state, weak_dispatcher,
                 shared_result](LocationAuthorization auth) {
    if (req->replied.exchange(true)) {
      return;
    }
    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([state, shared_result, auth]() {
        if (!state->IsShutdown() && *shared_result) {
          auto callback = std::move(*shared_result);
          callback(auth);
        }
      });
    }
  };

  try {
    op.Completed([req, finish](
                     const IAsyncOperation<GeolocationAccessStatus>& async_op,
                     AsyncStatus status) {
      LocationAuthorization auth = LocationAuthorization::kDenied;
      if (status == AsyncStatus::Completed) {
        try {
          auth = MapAccessStatus(async_op.GetResults());
        } catch (...) {
          auth = LocationAuthorization::kDenied;
        }
      }
      {
        std::lock_guard<std::mutex> lock(req->mutex);
        req->done = true;
        req->op = nullptr;
      }
      req->cv.notify_all();
      finish(auth);
    });
  } catch (...) {
    {
      std::lock_guard<std::mutex> lock(req->mutex);
      req->done = true;
      req->op = nullptr;
    }
    finish(LocationAuthorization::kDenied);
    return;
  }

  // Guard against a stalled OS consent dialog with a 30-second timeout.
  std::thread([req, finish]() {
    ScopedWinRtMta winrt_scope;
    bool timed_out = false;
    IAsyncOperation<GeolocationAccessStatus> to_cancel{nullptr};
    {
      std::unique_lock<std::mutex> lock(req->mutex);
      req->cv.wait_for(lock, std::chrono::seconds(30),
                       [&] { return req->done || req->cancelled; });
      if (!req->done && !req->cancelled) {
        timed_out = true;
        to_cancel = req->op;
        req->op = nullptr;
      }
    }
    if (timed_out) {
      if (to_cancel != nullptr) {
        try {
          to_cancel.Cancel();
        } catch (...) {
        }
      }
      finish(LocationAuthorization::kDenied);
    }
  }).detach();
}

void LocationWin::IsServiceEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<SharedState> state = state_;

  std::thread([state, weak_dispatcher, result = std::move(result)]() mutable {
    ScopedWinRtMta winrt_scope;
    bool enabled = false;
    try {
      Geolocator geolocator;
      const PositionStatus status = geolocator.LocationStatus();
      enabled = status != PositionStatus::Disabled &&
                status != PositionStatus::NotAvailable;
    } catch (...) {
      enabled = false;
    }

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([state, result = std::move(result), enabled]() mutable {
        if (!state->IsShutdown()) {
          result(enabled);
        }
      });
    }
  }).detach();
}

ErrorOr<std::optional<LocationFix>> LocationWin::LastKnown() {
  return state_->ReadFix();
}

void LocationWin::Current(
    bool precise, int64_t timeout_millis,
    std::function<void(ErrorOr<std::optional<LocationFix>> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<SharedState> state = state_;

  std::thread([state, weak_dispatcher, precise, timeout_millis,
               result = std::move(result)]() mutable {
    ScopedWinRtMta winrt_scope;
    std::optional<LocationFix> fix;

    auto req = std::make_shared<InFlightRequest>();
    if (state->RegisterOp(req)) {
      try {
        Geolocator geolocator;
        geolocator.DesiredAccuracy(precise ? PositionAccuracy::High
                                           : PositionAccuracy::Default);
        if (precise) {
          geolocator.DesiredAccuracyInMeters(100u);
        }

        const auto max_age = precise
                                 ? std::chrono::duration_cast<
                                       winrt::Windows::Foundation::TimeSpan>(
                                       std::chrono::seconds(15))
                                 : std::chrono::duration_cast<
                                       winrt::Windows::Foundation::TimeSpan>(
                                       std::chrono::minutes(5));
        const int64_t clamped_ms =
            std::clamp<int64_t>(timeout_millis, 1000, 60000);
        const auto timeout =
            std::chrono::duration_cast<winrt::Windows::Foundation::TimeSpan>(
                std::chrono::milliseconds(clamped_ms));

        auto op = geolocator.GetGeopositionAsync(max_age, timeout);
        bool already_cancelled = false;
        {
          std::lock_guard<std::mutex> lock(req->mutex);
          if (req->cancelled) {
            already_cancelled = true;
          } else {
            req->op = op;
          }
        }

        if (already_cancelled) {
          try {
            op.Cancel();
          } catch (...) {
          }
        } else {
          op.Completed(
              [req](const IAsyncOperation<Geoposition>&, AsyncStatus status) {
                {
                  std::lock_guard<std::mutex> lock(req->mutex);
                  req->status = status;
                  req->done = true;
                }
                req->cv.notify_one();
              });

          const auto wait_limit = std::chrono::milliseconds(clamped_ms + 500);
          bool completed_ok = false;
          {
            std::unique_lock<std::mutex> lock(req->mutex);
            req->cv.wait_for(lock, wait_limit,
                             [&] { return req->done || req->cancelled; });
            completed_ok = req->done && !req->cancelled &&
                           req->status == AsyncStatus::Completed;
          }

          if (completed_ok) {
            Geoposition pos = op.GetResults();
            if (pos != nullptr && pos.Coordinate() != nullptr &&
                pos.Coordinate().Point() != nullptr) {
              const auto coord = pos.Coordinate();
              const auto pos_val = coord.Point().Position();
              const double lat = pos_val.Latitude;
              const double lon = pos_val.Longitude;
              if (!std::isnan(lat) && !std::isnan(lon)) {
                const auto diff = winrt::clock::now() - coord.Timestamp();
                const int64_t age_ms = (std::max<int64_t>)(
                    0, std::chrono::duration_cast<std::chrono::milliseconds>(
                           diff)
                           .count());
                state->StoreFix(lat, lon, age_ms);
                fix.emplace(lat, lon, age_ms);
              }
            }
          } else {
            try {
              op.Cancel();
            } catch (...) {
            }
          }

          {
            std::lock_guard<std::mutex> lock(req->mutex);
            req->op = nullptr;
          }
        }
      } catch (...) {
        fix.reset();
      }
    }

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([state, result = std::move(result),
                  fix = std::move(fix)]() mutable {
        if (!state->IsShutdown()) {
          result(std::move(fix));
        }
      });
    }
  }).detach();
}

}  // namespace moodiary_native
