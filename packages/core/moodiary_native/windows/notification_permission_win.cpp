#include "notification_permission_win.h"

#include "win_utils.h"

#include <objbase.h>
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
  ScopedComInit com(COINIT_MULTITHREADED);
  try {
    auto notifier =
        ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
    return notifier.Setting() == NotificationSetting::Enabled;
  } catch (...) {
    return false;
  }
}

}  // namespace

NotificationPermissionWin::NotificationPermissionWin(
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : dispatcher_(std::move(dispatcher)) {}

void NotificationPermissionWin::IsEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<bool> weak_life = lifetime_;
  std::thread([weak_life, weak_disp, result = std::move(result)]() mutable {
    const bool enabled = CheckNotificationsEnabled();
    PostToUi(weak_disp, weak_life,
             [result = std::move(result), enabled]() mutable {
               result(enabled);
             });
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
