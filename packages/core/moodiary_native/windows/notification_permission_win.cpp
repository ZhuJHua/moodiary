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
  bool initialized = false;
  try {
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    initialized = true;
  } catch (const winrt::hresult_error&) {
  }

  bool enabled = false;
  try {
    auto notifier =
        ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
    enabled = notifier.Setting() == NotificationSetting::Enabled;
  } catch (...) {
    enabled = false;
  }

  if (initialized) {
    winrt::uninit_apartment();
  }
  return enabled;
}

}  // namespace

NotificationPermissionWin::NotificationPermissionWin(
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : alive_(std::make_shared<std::atomic<bool>>(true)),
      dispatcher_(std::move(dispatcher)) {}

NotificationPermissionWin::~NotificationPermissionWin() {
  alive_->store(false);
}

void NotificationPermissionWin::IsEnabled(
    std::function<void(ErrorOr<bool> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::shared_ptr<std::atomic<bool>> alive = alive_;

  std::thread([alive, weak_dispatcher, result = std::move(result)]() mutable {
    const bool enabled = CheckNotificationsEnabled();
    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([alive, result = std::move(result), enabled]() mutable {
        if (alive->load()) {
          result(enabled);
        }
      });
    }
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
