#include "reminder_notifications_win.h"

#include "win_utils.h"

#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>

#include <string>
#include <thread>
#include <utility>

namespace moodiary_native {

namespace {

using reminder_notifications::ErrorOr;
using reminder_notifications::FlutterError;
using reminder_notifications::ReminderSchedule;
using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::Foundation::IInspectable;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;

constexpr wchar_t kToastGroup[] = L"moodiary_reminder";
constexpr wchar_t kToastTag[] = L"reminder";

// An unpackaged app must register its AUMID before Windows will display toasts.
void RegisterAumid() {
  const std::wstring key =
      std::wstring(L"Software\\Classes\\AppUserModelId\\") + kMoodiaryAumid;
  constexpr wchar_t kDisplayName[] = L"Moodiary";
  RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), L"DisplayName", REG_SZ,
                  kDisplayName, sizeof(kDisplayName));
}

}  // namespace

ReminderNotificationsWin::ReminderNotificationsWin(
    flutter::BinaryMessenger* messenger,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : events_(messenger), dispatcher_(std::move(dispatcher)) {
  RegisterAumid();
}

void ReminderNotificationsWin::SetSchedule(
    const ReminderSchedule&,
    std::function<void(std::optional<FlutterError> reply)> result) {
  // Dart schedules in-process on Windows and forwards only empty schedules.
  Clear(std::move(result));
}

void ReminderNotificationsWin::Clear(
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::thread([this, dispatcher = dispatcher_, result = std::move(result)] {
    ScopedComInit com;
    try {
      ToastNotificationManager::History().RemoveGroup(kToastGroup,
                                                      kMoodiaryAumid);
    } catch (const winrt::hresult_error&) {
      // Windows has no history for an app that never showed a toast.
    }
    dispatcher->Post([this, result] {
      active_ = nullptr;
      result(std::nullopt);
    });
  }).detach();
}

void ReminderNotificationsWin::ShowTest(
    const std::string& title, const std::string& body,
    const std::string& channel_name,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::thread([this, dispatcher = dispatcher_, title, body,
               result = std::move(result)] {
    ScopedComInit com;
    try {
      XmlDocument xml;
      xml.LoadXml(
          L"<toast><visual><binding template=\"ToastGeneric\"><text/><text/>"
          L"</binding></visual></toast>");
      const auto texts = xml.GetElementsByTagName(L"text");
      texts.Item(0).InnerText(Utf8ToWide(title));
      texts.Item(1).InnerText(Utf8ToWide(body));
      ToastNotification toast(xml);
      toast.Tag(kToastTag);
      toast.Group(kToastGroup);
      toast.Activated([this, dispatcher](const ToastNotification&,
                                         const IInspectable&) {
        dispatcher->Post(
            [this] { events_.OnTap([] {}, [](const FlutterError&) {}); });
      });
      ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid).Show(toast);
      dispatcher->Post([this, toast, result] {
        active_ = toast;
        result(std::nullopt);
      });
    } catch (const winrt::hresult_error& e) {
      dispatcher->Post(
          [result, error = FlutterError("toast_failed",
                                        FormatHResult(e.code()))] {
            result(error);
          });
    }
  }).detach();
}

ErrorOr<bool> ReminderNotificationsWin::IsChannelEnabled() { return true; }

ErrorOr<bool> ReminderNotificationsWin::ConsumeLaunchTap() { return false; }

}  // namespace moodiary_native
