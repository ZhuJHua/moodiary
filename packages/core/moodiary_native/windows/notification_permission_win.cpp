#include "notification_permission_win.h"

#include "win_utils.h"

#include <shellapi.h>
#include <winrt/Windows.UI.Notifications.h>

#include <thread>
#include <utility>

namespace moodiary_native {

namespace {

using notification_permission::ErrorOr;
using notification_permission::FlutterError;
using winrt::Windows::UI::Notifications::NotificationSetting;
using winrt::Windows::UI::Notifications::ToastNotificationManager;

bool CheckNotificationsEnabled() {
  ScopedComInit com;
  try {
    auto notifier =
        ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
    return notifier.Setting() == NotificationSetting::Enabled;
  } catch (const winrt::hresult_error& e) {
    // Windows keeps no setting for an app that never showed a toast.
    return e.code() == HRESULT_FROM_WIN32(ERROR_NOT_FOUND);
  }
}

}  // namespace

NotificationPermissionWin::NotificationPermissionWin(
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : dispatcher_(std::move(dispatcher)) {}

void NotificationPermissionWin::IsEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::thread([dispatcher = dispatcher_, result = std::move(result)] {
    dispatcher->Post(
        [result, enabled = CheckNotificationsEnabled()] { result(enabled); });
  }).detach();
}

void NotificationPermissionWin::Request(
    std::function<void(ErrorOr<bool> reply)> result) {
  IsEnabled(std::move(result));
}

std::optional<FlutterError> NotificationPermissionWin::OpenSettings() {
  ShellExecuteW(nullptr, L"open", L"ms-settings:notifications", nullptr,
                nullptr, SW_SHOWNORMAL);
  return std::nullopt;
}

}  // namespace moodiary_native
