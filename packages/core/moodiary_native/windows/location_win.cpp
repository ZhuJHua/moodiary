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

}  // namespace

struct LocationWin::SharedState {
  std::mutex cache_mutex;
  std::optional<CachedFix> last_fix;

  std::mutex ops_mutex;
  bool shutdown = false;
  std::vector<std::weak_ptr<InFlightRequest>> active_ops;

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

  void Shutdown() {
    std::vector<std::shared_ptr<InFlightRequest>> to_cancel;
    {
      std::lock_guard<std::mutex> lock(ops_mutex);
      shutdown = true;
      for (const auto& weak : active_ops) {
        if (auto req = weak.lock()) {
          to_cancel.push_back(std::move(req));
        }
      }
      active_ops.clear();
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
  }
};

LocationWin::LocationWin(std::shared_ptr<UiThreadDispatcher> dispatcher)
    : state_(std::make_shared<SharedState>()),
      dispatcher_(std::move(dispatcher)) {}

LocationWin::~LocationWin() { state_->Shutdown(); }

void LocationWin::RequestPermission(
    std::function<void(ErrorOr<LocationAuthorization> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<SharedState> state = state_;

  std::thread([state, weak_dispatcher, result = std::move(result)]() mutable {
    ScopedWinRtMta winrt_scope;
    LocationAuthorization auth = LocationAuthorization::kDenied;
    try {
      auto op = Geolocator::RequestAccessAsync();
      struct PermWait {
        std::mutex mutex;
        std::condition_variable cv;
        bool done = false;
        AsyncStatus status = AsyncStatus::Started;
      };
      auto wait = std::make_shared<PermWait>();
      op.Completed([wait](const IAsyncOperation<GeolocationAccessStatus>&,
                          AsyncStatus status) {
        {
          std::lock_guard<std::mutex> lock(wait->mutex);
          wait->status = status;
          wait->done = true;
        }
        wait->cv.notify_one();
      });

      bool completed_ok = false;
      bool timed_out = false;
      {
        std::unique_lock<std::mutex> lock(wait->mutex);
        wait->cv.wait_for(lock, std::chrono::seconds(30),
                          [&] { return wait->done; });
        completed_ok = wait->done && wait->status == AsyncStatus::Completed;
        timed_out = !wait->done;
      }

      if (completed_ok) {
        switch (op.GetResults()) {
          case GeolocationAccessStatus::Allowed:
            auth = LocationAuthorization::kGranted;
            break;
          case GeolocationAccessStatus::Denied:
            auth = LocationAuthorization::kDeniedForever;
            break;
          case GeolocationAccessStatus::Unspecified:
          default:
            auth = LocationAuthorization::kDenied;
            break;
        }
      } else if (timed_out) {
        try {
          op.Cancel();
        } catch (...) {
        }
      }
    } catch (...) {
      auth = LocationAuthorization::kDenied;
    }

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([state, result = std::move(result), auth]() mutable {
        std::lock_guard<std::mutex> lock(state->ops_mutex);
        if (!state->shutdown) {
          result(auth);
        }
      });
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
        std::lock_guard<std::mutex> lock(state->ops_mutex);
        if (!state->shutdown) {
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
        std::lock_guard<std::mutex> lock(state->ops_mutex);
        if (!state->shutdown) {
          result(std::move(fix));
        }
      });
    }
  }).detach();
}

}  // namespace moodiary_native
