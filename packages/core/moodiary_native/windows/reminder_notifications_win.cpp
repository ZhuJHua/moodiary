#include "reminder_notifications_win.h"

#include "win_utils.h"

#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.h>

#include <mutex>
#include <string>
#include <string_view>
#include <thread>
#include <utility>

namespace moodiary_native {

namespace {

using reminder_notifications::ErrorOr;
using reminder_notifications::FlutterError;
using reminder_notifications::ReminderNotificationsEvents;
using reminder_notifications::ReminderSchedule;
using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::Foundation::IInspectable;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;

constexpr wchar_t kToastGroup[] = L"moodiary_reminder";
constexpr wchar_t kToastTag[] = L"reminder";

std::wstring XmlEscape(std::wstring_view input) {
  std::wstring out;
  out.reserve(input.size());
  for (wchar_t ch : input) {
    switch (ch) {
      case L'&': out.append(L"&amp;"); break;
      case L'<': out.append(L"&lt;"); break;
      case L'>': out.append(L"&gt;"); break;
      case L'"': out.append(L"&quot;"); break;
      case L'\'': out.append(L"&apos;"); break;
      default:
        if (ch >= 0x20 || ch == L'\t' || ch == L'\n' || ch == L'\r') {
          out.push_back(ch);
        }
        break;
    }
  }
  return out;
}

std::wstring BuildToastXml(const std::string& title, const std::string& body) {
  return L"<toast><visual><binding template=\"ToastGeneric\"><text>" +
         XmlEscape(Utf8ToWide(title)) + L"</text><text>" +
         XmlEscape(Utf8ToWide(body)) +
         L"</text></binding></visual>"
         L"<audio src=\"ms-winsoundevent:Notification.Default\"/>"
         L"</toast>";
}

// An unpackaged app must register its AUMID before Windows will display toasts.
void RegisterAumid() {
  const std::wstring key =
      std::wstring(L"Software\\Classes\\AppUserModelId\\") + kMoodiaryAumid;
  constexpr wchar_t kDisplayName[] = L"Moodiary";
  RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), L"DisplayName", REG_SZ,
                  kDisplayName, sizeof(kDisplayName));
}

}  // namespace

struct ReminderNotificationsWin::ToastState {
  std::mutex mutex;
  bool shutdown = false;
  ToastNotification active{nullptr};
  winrt::event_token token{};

  void DetachActiveLocked() {
    if (!active) return;
    try {
      active.Activated(token);
    } catch (...) {
    }
    active = nullptr;
    token = {};
  }
};

ReminderNotificationsWin::ReminderNotificationsWin(
    flutter::BinaryMessenger* messenger,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : events_(std::make_shared<ReminderNotificationsEvents>(messenger)),
      dispatcher_(std::move(dispatcher)),
      state_(std::make_shared<ToastState>()) {
  RegisterAumid();
}

ReminderNotificationsWin::~ReminderNotificationsWin() {
  std::lock_guard<std::mutex> lock(state_->mutex);
  state_->shutdown = true;
  state_->DetachActiveLocked();
}

void ReminderNotificationsWin::SetSchedule(
    const ReminderSchedule& schedule,
    std::function<void(std::optional<FlutterError> reply)> result) {
  // Dart schedules in-process on Windows; clearing slots drops any stale toast.
  if (schedule.slots().empty()) {
    Clear(std::move(result));
    return;
  }
  result(std::nullopt);
}

void ReminderNotificationsWin::Clear(
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::thread([dispatcher = dispatcher_, state = state_,
               result = std::move(result)] {
    ScopedComInit com;
    {
      std::lock_guard<std::mutex> lock(state->mutex);
      state->DetachActiveLocked();
    }
    try {
      ToastNotificationManager::History().RemoveGroup(kToastGroup,
                                                      kMoodiaryAumid);
    } catch (const winrt::hresult_error&) {
      // Windows has no history for an app that never showed a toast.
    }
    dispatcher->Post([result] { result(std::nullopt); });
  }).detach();
}

void ReminderNotificationsWin::ShowTest(
    const std::string& title, const std::string& body,
    const std::string& channel_name,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::thread([dispatcher = dispatcher_, state = state_, events = events_,
               title, body, result = std::move(result)] {
    ScopedComInit com;
    std::optional<FlutterError> error;
    try {
      XmlDocument xml;
      xml.LoadXml(BuildToastXml(title, body));
      ToastNotification toast(xml);
      toast.Tag(kToastTag);
      toast.Group(kToastGroup);
      auto token = toast.Activated([dispatcher, events](
                                       const ToastNotification&,
                                       const IInspectable&) {
        dispatcher->Post([events] {
          events->OnTap([] {}, [](const FlutterError&) {});
        });
      });
      {
        std::lock_guard<std::mutex> lock(state->mutex);
        if (state->shutdown) {
          toast.Activated(token);
          return;
        }
        state->DetachActiveLocked();
        state->active = toast;
        state->token = token;
      }
      ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid).Show(toast);
    } catch (const winrt::hresult_error& e) {
      {
        std::lock_guard<std::mutex> lock(state->mutex);
        state->DetachActiveLocked();
      }
      error = FlutterError("toast_failed", FormatHResult(e.code()));
    }
    dispatcher->Post([result, error = std::move(error)] { result(error); });
  }).detach();
}

ErrorOr<bool> ReminderNotificationsWin::IsChannelEnabled() { return true; }

ErrorOr<bool> ReminderNotificationsWin::ConsumeLaunchTap() { return false; }

}  // namespace moodiary_native
