#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_LOCATION_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_LOCATION_WIN_H_

#include <chrono>
#include <functional>
#include <memory>
#include <optional>

#include "location.g.h"

namespace moodiary_native {

class UiThreadDispatcher;

class LocationWin : public location::LocationApi {
 public:
  explicit LocationWin(std::shared_ptr<UiThreadDispatcher> dispatcher);
  ~LocationWin() override = default;

  void RequestPermission(
      std::function<void(location::ErrorOr<location::LocationAuthorization> reply)>
          result) override;
  void IsServiceEnabled(
      std::function<void(location::ErrorOr<bool> reply)> result) override;
  location::ErrorOr<std::optional<location::LocationFix>> LastKnown() override;
  void Current(
      bool precise, int64_t timeout_millis,
      std::function<
          void(location::ErrorOr<std::optional<location::LocationFix>> reply)>
          result) override;

 private:
  struct CachedFix {
    double latitude;
    double longitude;
    std::chrono::steady_clock::time_point taken_at;
  };

  std::shared_ptr<UiThreadDispatcher> dispatcher_;
  std::optional<CachedFix> last_fix_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_LOCATION_WIN_H_
