#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_NOTIFICATION_PERMISSION_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_NOTIFICATION_PERMISSION_WIN_H_

#include <functional>
#include <memory>
#include <optional>

#include "notification_permission.g.h"

namespace moodiary_native {

class UiThreadDispatcher;

class NotificationPermissionWin
    : public notification_permission::NotificationPermissionApi {
 public:
  explicit NotificationPermissionWin(
      std::shared_ptr<UiThreadDispatcher> dispatcher);
  ~NotificationPermissionWin() override = default;

  void IsEnabled(
      std::function<void(notification_permission::ErrorOr<bool> reply)> result)
      override;
  void Request(
      std::function<void(notification_permission::ErrorOr<bool> reply)> result)
      override;
  std::optional<notification_permission::FlutterError> OpenSettings() override;

 private:
  std::shared_ptr<bool> lifetime_ = std::make_shared<bool>(true);
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_NOTIFICATION_PERMISSION_WIN_H_
