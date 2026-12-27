#include "reminder_notifications_win.h"

#include "include/moodiary_native/reminder_tap.h"
#include "win_utils.h"

#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.h>

#include <algorithm>
#include <condition_variable>
#include <ctime>
#include <cwchar>
#include <deque>
#include <iterator>
#include <mutex>
#include <string>
#include <string_view>
#include <thread>
#include <utility>
#include <vector>

namespace moodiary_native {

namespace {

using reminder_notifications::ErrorOr;
using reminder_notifications::FlutterError;
using reminder_notifications::ReminderNotificationsEvents;
using reminder_notifications::ReminderSchedule;
using reminder_notifications::ReminderSlot;
using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::UI::Notifications::ScheduledToastNotification;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;
using winrt::Windows::UI::Notifications::ToastNotifier;

constexpr wchar_t kToastGroup[] = L"moodiary_reminder";
constexpr std::time_t kMinScheduleLeadSeconds = 5;
// Windows toasts do not repeat; every launch and resume refills this window.
constexpr int kScheduleDays = 30;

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

// Scheduled toasts raise no in-process event, so a tap launches the protocol.
std::wstring BuildToastXml(const std::string& title, const std::string& body) {
  return L"<toast activationType=\"protocol\" launch=\"" +
         std::wstring(kReminderTapProtocol) +
         L":tap\"><visual><binding template=\"ToastGeneric\"><text>" +
         XmlEscape(Utf8ToWide(title)) + L"</text><text>" +
         XmlEscape(Utf8ToWide(body)) +
         L"</text></binding></visual>"
         L"<audio src=\"ms-winsoundevent:Notification.Default\"/>"
         L"</toast>";
}

void SetClassValue(const std::wstring& key, const wchar_t* name,
                   const std::wstring& value) {
  RegSetKeyValueW(HKEY_CURRENT_USER, (L"Software\\Classes\\" + key).c_str(),
                  name, REG_SZ, value.c_str(),
                  static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
}

// An unpackaged app has to register its AUMID before toasts can show.
void RegisterToastIdentity() {
  wchar_t exe[MAX_PATH];
  const DWORD length =
      GetModuleFileNameW(nullptr, exe, static_cast<DWORD>(std::size(exe)));
  if (length == 0 || length == std::size(exe)) return;
  SetClassValue(std::wstring(L"AppUserModelId\\") + kMoodiaryAumid,
                L"DisplayName", L"Moodiary");
  SetClassValue(kReminderTapProtocol, nullptr, L"URL:Moodiary");
  SetClassValue(kReminderTapProtocol, L"URL Protocol", L"");
  SetClassValue(std::wstring(kReminderTapProtocol) +
                    L"\\shell\\open\\command",
                nullptr, L"\"" + std::wstring(exe) + L"\" \"%1\"");
}

}  // namespace

// Serializes WinRT toast calls on one MTA worker so schedule updates never
// interleave.
class ReminderNotificationsWin::SerialWorker {
 public:
  SerialWorker() : thread_([this] { Run(); }) {}

  ~SerialWorker() {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      stopping_ = true;
    }
    cv_.notify_one();
    thread_.join();
  }

  SerialWorker(const SerialWorker&) = delete;
  SerialWorker& operator=(const SerialWorker&) = delete;

  void Enqueue(std::function<void()> task) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      tasks_.push_back(std::move(task));
    }
    cv_.notify_one();
  }

 private:
  void Run() {
    ScopedComInit com;
    for (;;) {
      std::function<void()> task;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        cv_.wait(lock, [&] { return stopping_ || !tasks_.empty(); });
        if (stopping_ && tasks_.empty()) break;
        task = std::move(tasks_.front());
        tasks_.pop_front();
      }
      task();
    }
  }

  std::mutex mutex_;
  std::condition_variable cv_;
  std::deque<std::function<void()>> tasks_;
  bool stopping_ = false;
  std::thread thread_;
};

ReminderNotificationsWin::ReminderNotificationsWin(
    flutter::PluginRegistrarWindows* registrar,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : registrar_(registrar),
      events_(
          std::make_unique<ReminderNotificationsEvents>(registrar->messenger())),
      dispatcher_(std::move(dispatcher)),
      worker_(std::make_unique<SerialWorker>()),
      pending_tap_(std::wcsstr(GetCommandLineW(), kReminderTapProtocol) !=
                   nullptr) {
  RegisterToastIdentity();
  const UINT reveal_message = RegisterWindowMessageW(kRevealWindowMessage);
  window_proc_id_ = registrar_->RegisterTopLevelWindowProcDelegate(
      [this, reveal_message](HWND, UINT message, WPARAM wparam,
                             LPARAM) -> std::optional<LRESULT> {
        if (message == reveal_message && wparam != 0) HandleTap();
        return std::nullopt;
      });
}

ReminderNotificationsWin::~ReminderNotificationsWin() {
  registrar_->UnregisterTopLevelWindowProcDelegate(window_proc_id_);
}

void ReminderNotificationsWin::HandleTap() {
  if (events_ready_) {
    events_->OnTap([] {}, [](const FlutterError&) {});
  } else {
    pending_tap_ = true;
  }
}

void ReminderNotificationsWin::RunToastTask(
    std::function<std::optional<FlutterError>()> task,
    std::function<void(std::optional<FlutterError> reply)> result) {
  worker_->Enqueue([this, task = std::move(task), result = std::move(result)] {
    dispatcher_->Post([result, error = task()] { result(error); });
  });
}

std::vector<ReminderNotificationsWin::PlannedToast>
ReminderNotificationsWin::PlanToasts(const flutter::EncodableList& slots) {
  _tzset();
  const std::time_t now = std::time(nullptr);
  std::vector<PlannedToast> plan;
  for (const auto& entry : slots) {
    const auto& slot = std::any_cast<const ReminderSlot&>(
        std::get<flutter::CustomEncodableValue>(entry));
    for (int day = 0; day < kScheduleDays; ++day) {
      std::tm date{};
      localtime_s(&date, &now);
      date.tm_mday += day;
      date.tm_hour = static_cast<int>(slot.hour());
      date.tm_min = static_cast<int>(slot.minute());
      date.tm_sec = 0;
      date.tm_isdst = -1;
      const std::time_t at = std::mktime(&date);
      const int weekday = date.tm_wday == 0 ? 7 : date.tm_wday;
      if (at < now + kMinScheduleLeadSeconds ||
          std::ranges::none_of(slot.weekdays(), [&](const auto& value) {
            return value.LongValue() == weekday;
          })) {
        continue;
      }
      plan.push_back({at, slot.title(), slot.body()});
    }
  }
  return plan;
}

std::optional<FlutterError> ReminderNotificationsWin::ApplySchedule(
    const flutter::EncodableList& slots) {
  try {
    ToastNotificationManager::History().RemoveGroup(kToastGroup,
                                                    kMoodiaryAumid);
  } catch (const winrt::hresult_error&) {
    // Windows has no history for an app that never showed a toast.
  }

  // Dart refreshes the schedule on every window focus.
  auto plan = PlanToasts(slots);
  if (applied_ == plan) return std::nullopt;
  applied_.reset();
  try {
    const ToastNotifier notifier =
        ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
    for (const auto& item : notifier.GetScheduledToastNotifications()) {
      if (item.Group() == kToastGroup) notifier.RemoveFromSchedule(item);
    }
    for (size_t i = 0; i < plan.size(); ++i) {
      XmlDocument xml;
      xml.LoadXml(BuildToastXml(plan[i].title, plan[i].body));
      ScheduledToastNotification toast(xml,
                                       winrt::clock::from_time_t(plan[i].at));
      toast.Tag(std::to_wstring(i));
      toast.Group(kToastGroup);
      notifier.AddToSchedule(toast);
    }
  } catch (const winrt::hresult_error& e) {
    return FlutterError("schedule_failed", FormatHResult(e.code()));
  }
  applied_ = std::move(plan);
  return std::nullopt;
}

void ReminderNotificationsWin::SetSchedule(
    const ReminderSchedule& schedule,
    std::function<void(std::optional<FlutterError> reply)> result) {
  RunToastTask(
      [this, slots = schedule.slots()] { return ApplySchedule(slots); },
      std::move(result));
}

void ReminderNotificationsWin::Clear(
    std::function<void(std::optional<FlutterError> reply)> result) {
  RunToastTask([this] { return ApplySchedule({}); }, std::move(result));
}

void ReminderNotificationsWin::ShowTest(
    const std::string& title, const std::string& body,
    const std::string& channel_name,
    std::function<void(std::optional<FlutterError> reply)> result) {
  RunToastTask(
      [title, body]() -> std::optional<FlutterError> {
        try {
          XmlDocument xml;
          xml.LoadXml(BuildToastXml(title, body));
          ToastNotification toast(xml);
          toast.Tag(L"test");
          toast.Group(kToastGroup);
          ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid)
              .Show(toast);
          return std::nullopt;
        } catch (const winrt::hresult_error& e) {
          return FlutterError("toast_failed", FormatHResult(e.code()));
        }
      },
      std::move(result));
}

ErrorOr<bool> ReminderNotificationsWin::IsChannelEnabled() { return true; }

ErrorOr<bool> ReminderNotificationsWin::ConsumeLaunchTap() {
  events_ready_ = true;
  return std::exchange(pending_tap_, false);
}

}  // namespace moodiary_native
