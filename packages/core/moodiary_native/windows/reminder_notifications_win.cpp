#include "reminder_notifications_win.h"

#include "win_utils.h"

#include <objbase.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.h>

#include <condition_variable>
#include <cstdio>
#include <ctime>
#include <deque>
#include <mutex>
#include <set>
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
using winrt::Windows::Foundation::IInspectable;
using winrt::Windows::UI::Notifications::NotificationSetting;
using winrt::Windows::UI::Notifications::ScheduledToastNotification;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;
using winrt::Windows::UI::Notifications::ToastNotifier;

constexpr wchar_t kToastGroup[] = L"moodiary_reminder";
constexpr wchar_t kRevealWindowMessageName[] =
    L"cn.yooss.moodiary.revealWindow";

constexpr ULONGLONG kTicksPerSecond = 10000000ULL;
constexpr ULONGLONG kMinScheduleLeadTicks = 5ULL * kTicksPerSecond;
constexpr ULONGLONG kScheduleHorizonTicks = 7ULL * 86400ULL * kTicksPerSecond;
constexpr size_t kMaxRetainedActiveToasts = 8;

struct SlotCopy {
  int64_t id = 0;
  int64_t hour = 0;
  int64_t minute = 0;
  std::set<int> weekdays;
  std::string title;
  std::string body;
};

ULONGLONG FileTimeToTicks(const FILETIME& ft) {
  return (static_cast<ULONGLONG>(ft.dwHighDateTime) << 32) | ft.dwLowDateTime;
}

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
  return L"<toast launch=\"action=reminder_tap\">"
         L"<visual><binding template=\"ToastGeneric\"><text>" +
         XmlEscape(Utf8ToWide(title)) + L"</text><text>" +
         XmlEscape(Utf8ToWide(body)) +
         L"</text></binding></visual>"
         L"<audio src=\"ms-winsoundevent:Notification.Default\"/>"
         L"</toast>";
}

// WinRT toast tags are limited to 16 characters.
std::wstring BuildSlotTag(int64_t slot_id, int dart_weekday) {
  wchar_t buf[17];
  std::swprintf(buf, std::size(buf), L"r%012llx_%d",
                static_cast<unsigned long long>(slot_id) & 0xFFFFFFFFFFFFULL,
                dart_weekday);
  return buf;
}

std::optional<ToastNotifier> TryCreateToastNotifier() {
  try {
    return ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
  } catch (...) {
    return std::nullopt;
  }
}

void ClearMoodiaryToasts(const ToastNotifier* notifier) {
  if (notifier) {
    std::vector<ScheduledToastNotification> to_remove;
    try {
      for (const auto& item : notifier->GetScheduledToastNotifications()) {
        if (item.Group() == kToastGroup) to_remove.push_back(item);
      }
    } catch (...) {
    }
    for (const auto& item : to_remove) {
      try {
        notifier->RemoveFromSchedule(item);
      } catch (...) {
      }
    }
  }
  try {
    ToastNotificationManager::History().RemoveGroup(kToastGroup,
                                                    kMoodiaryAumid);
  } catch (...) {
  }
}

}  // namespace

struct ReminderNotificationsWin::TapRelay {
  std::mutex mutex;
  flutter::PluginRegistrarWindows* registrar = nullptr;
  ReminderNotificationsEvents* events = nullptr;
  bool events_ready = false;
  bool pending_tap = false;
  std::weak_ptr<UiThreadDispatcher> dispatcher;

  static void DispatchActivated(const std::weak_ptr<TapRelay>& weak_relay) {
    auto relay = weak_relay.lock();
    if (!relay) return;
    PostToUi(relay->dispatcher, weak_relay, [](TapRelay& r) {
      HWND root = nullptr;
      ReminderNotificationsEvents* target = nullptr;
      {
        std::lock_guard<std::mutex> lock(r.mutex);
        if (r.registrar) root = GetRootWindow(r.registrar);
        if (r.events) {
          if (r.events_ready) {
            target = r.events;
          } else {
            r.pending_tap = true;
          }
        }
      }
      if (root) {
        if (const UINT msg = RegisterWindowMessageW(kRevealWindowMessageName);
            msg != 0) {
          PostMessageW(root, msg, 0, 0);
        }
      }
      if (target) target->OnTap([] {}, [](const FlutterError&) {});
    });
  }

  bool IsAlive() {
    std::lock_guard<std::mutex> lock(mutex);
    return registrar != nullptr;
  }

  static void PostReply(const std::weak_ptr<UiThreadDispatcher>& weak_disp,
                        const std::weak_ptr<TapRelay>& weak_relay,
                        std::function<void(std::optional<FlutterError>)> result,
                        std::optional<FlutterError> error) {
    PostToUi(weak_disp, weak_relay,
             [result = std::move(result), error = std::move(error)](
                 TapRelay& r) mutable {
               if (r.IsAlive()) result(std::move(error));
             });
  }

  bool ConsumeLaunchTap() {
    std::lock_guard<std::mutex> lock(mutex);
    events_ready = true;
    return std::exchange(pending_tap, false);
  }

  void Invalidate() {
    std::lock_guard<std::mutex> lock(mutex);
    registrar = nullptr;
    events = nullptr;
    events_ready = false;
    pending_tap = false;
  }
};

// Serializes WinRT toast calls on one MTA worker so schedule updates never
// interleave and retained toasts release before CoUninitialize().
class ReminderNotificationsWin::SerialWorker {
 public:
  SerialWorker() : thread_([this] { Run(); }) {}

  ~SerialWorker() {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      stopping_ = true;
    }
    cv_.notify_one();
    if (thread_.joinable()) thread_.join();
  }

  SerialWorker(const SerialWorker&) = delete;
  SerialWorker& operator=(const SerialWorker&) = delete;

  void Enqueue(std::function<void(std::vector<ToastNotification>&)> task) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (stopping_) return;
      tasks_.push_back(std::move(task));
    }
    cv_.notify_one();
  }

 private:
  void Run() {
    ScopedComInit com(COINIT_MULTITHREADED);
    // Declared after `com` so WinRT references release before CoUninitialize().
    std::vector<ToastNotification> active_toasts;
    for (;;) {
      std::function<void(std::vector<ToastNotification>&)> task;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        cv_.wait(lock, [&] { return stopping_ || !tasks_.empty(); });
        if (stopping_ && tasks_.empty()) break;
        task = std::move(tasks_.front());
        tasks_.pop_front();
      }
      if (task) task(active_toasts);
    }
  }

  std::mutex mutex_;
  std::condition_variable cv_;
  std::deque<std::function<void(std::vector<ToastNotification>&)>> tasks_;
  bool stopping_ = false;
  std::thread thread_;
};

ReminderNotificationsWin::ReminderNotificationsWin(
    flutter::PluginRegistrarWindows* registrar,
    std::shared_ptr<UiThreadDispatcher> dispatcher)
    : events_(
          std::make_unique<ReminderNotificationsEvents>(registrar->messenger())),
      tap_relay_(std::make_shared<TapRelay>()),
      dispatcher_(std::move(dispatcher)),
      worker_(std::make_unique<SerialWorker>()) {
  tap_relay_->registrar = registrar;
  tap_relay_->events = events_.get();
  tap_relay_->dispatcher = dispatcher_;
}

ReminderNotificationsWin::~ReminderNotificationsWin() {
  tap_relay_->Invalidate();
  worker_.reset();
  events_.reset();
}

void ReminderNotificationsWin::SetSchedule(
    const ReminderSchedule& schedule,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::vector<SlotCopy> slots;
  slots.reserve(schedule.slots().size());
  for (const auto& entry : schedule.slots()) {
    const auto* custom = std::get_if<flutter::CustomEncodableValue>(&entry);
    if (!custom || custom->type() != typeid(ReminderSlot)) continue;
    const auto& slot = std::any_cast<const ReminderSlot&>(*custom);
    SlotCopy copy{slot.id(), slot.hour(), slot.minute(), {},
                  slot.title(), slot.body()};
    for (const auto& wd_val : slot.weekdays()) {
      if (std::holds_alternative<int32_t>(wd_val) ||
          std::holds_alternative<int64_t>(wd_val)) {
        if (const int wd = static_cast<int>(wd_val.LongValue());
            wd >= 1 && wd <= 7) {
          copy.weekdays.insert(wd);
        }
      }
    }
    if (!copy.weekdays.empty() && copy.hour >= 0 && copy.hour <= 23 &&
        copy.minute >= 0 && copy.minute <= 59) {
      slots.push_back(std::move(copy));
    }
  }

  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([slots = std::move(slots), weak_disp, weak_relay,
                    result = std::move(result)](
                       std::vector<ToastNotification>&) mutable {
    std::optional<FlutterError> error;

    if (auto notifier = TryCreateToastNotifier()) {
      ClearMoodiaryToasts(&*notifier);

      bool enabled = false;
      try {
        enabled = notifier->Setting() == NotificationSetting::Enabled;
      } catch (...) {
      }

      if (enabled && !slots.empty()) {
        SYSTEMTIME now_local = {};
        GetLocalTime(&now_local);
        FILETIME now_utc = {};
        GetSystemTimeAsFileTime(&now_utc);
        const ULONGLONG now_ticks = FileTimeToTicks(now_utc);
        const ULONGLONG min_ticks = now_ticks + kMinScheduleLeadTicks;
        const ULONGLONG max_ticks = now_ticks + kScheduleHorizonTicks;

        for (const SlotCopy& slot : slots) {
          XmlDocument xml;
          try {
            xml.LoadXml(BuildToastXml(slot.title, slot.body));
          } catch (const winrt::hresult_error& e) {
            if (!error) error.emplace("schedule_failed", FormatHResult(e.code()));
            continue;
          }

          std::set<int> scheduled_weekdays;
          for (int day_offset = 0; day_offset <= 7; ++day_offset) {
            std::tm local_tm{};
            local_tm.tm_year = now_local.wYear - 1900;
            local_tm.tm_mon = now_local.wMonth - 1;
            local_tm.tm_mday = now_local.wDay + day_offset;
            local_tm.tm_hour = 12;
            local_tm.tm_isdst = -1;
            if (std::mktime(&local_tm) == static_cast<std::time_t>(-1)) continue;

            const int wd = local_tm.tm_wday == 0 ? 7 : local_tm.tm_wday;
            if (!slot.weekdays.contains(wd) || scheduled_weekdays.contains(wd)) {
              continue;
            }

            SYSTEMTIME cand_local{
                .wYear = static_cast<WORD>(local_tm.tm_year + 1900),
                .wMonth = static_cast<WORD>(local_tm.tm_mon + 1),
                .wDay = static_cast<WORD>(local_tm.tm_mday),
                .wHour = static_cast<WORD>(slot.hour),
                .wMinute = static_cast<WORD>(slot.minute),
            };
            SYSTEMTIME cand_utc = {};
            FILETIME cand_ft = {};
            if (!TzSpecificLocalTimeToSystemTime(nullptr, &cand_local,
                                                 &cand_utc) ||
                !SystemTimeToFileTime(&cand_utc, &cand_ft)) {
              continue;
            }
            const ULONGLONG ticks = FileTimeToTicks(cand_ft);
            if (ticks < min_ticks || ticks > max_ticks) continue;

            try {
              ScheduledToastNotification scheduled(
                  xml, winrt::clock::from_file_time(cand_ft));
              const std::wstring tag = BuildSlotTag(slot.id, wd);
              scheduled.Tag(tag);
              scheduled.Id(tag);
              scheduled.Group(kToastGroup);
              notifier->AddToSchedule(scheduled);
              scheduled_weekdays.insert(wd);
            } catch (const winrt::hresult_error& e) {
              if (!error) {
                error.emplace("schedule_failed", FormatHResult(e.code()));
              }
            } catch (...) {
            }
          }
        }
      }
    }

    TapRelay::PostReply(weak_disp, weak_relay, std::move(result),
                        std::move(error));
  });
}

void ReminderNotificationsWin::Clear(
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([weak_disp, weak_relay, result = std::move(result)](
                       std::vector<ToastNotification>&) mutable {
    auto notifier = TryCreateToastNotifier();
    ClearMoodiaryToasts(notifier ? &*notifier : nullptr);
    TapRelay::PostReply(weak_disp, weak_relay, std::move(result), std::nullopt);
  });
}

void ReminderNotificationsWin::ShowTest(
    const std::string& title, const std::string& body,
    const std::string& channel_name,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_disp = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([title, body, weak_disp, weak_relay,
                    result = std::move(result)](
                       std::vector<ToastNotification>& active_toasts) mutable {
    std::optional<FlutterError> error;

    if (auto notifier = TryCreateToastNotifier()) {
      try {
        XmlDocument xml;
        xml.LoadXml(BuildToastXml(title, body));
        ToastNotification toast(xml);
        toast.Tag(L"test");
        toast.Group(kToastGroup);
        toast.Activated([weak_relay](const ToastNotification&,
                                     const IInspectable&) {
          TapRelay::DispatchActivated(weak_relay);
        });
        notifier->Show(toast);
        if (active_toasts.size() >= kMaxRetainedActiveToasts) {
          active_toasts.erase(active_toasts.begin());
        }
        active_toasts.push_back(std::move(toast));
      } catch (const winrt::hresult_error& e) {
        error.emplace("toast_failed", FormatHResult(e.code()));
      } catch (...) {
        error.emplace("toast_failed", "Failed to show test notification.");
      }
    } else {
      error.emplace("toast_unavailable",
                    "Windows toast notifier is unavailable for AUMID.");
    }

    TapRelay::PostReply(weak_disp, weak_relay, std::move(result),
                        std::move(error));
  });
}

ErrorOr<bool> ReminderNotificationsWin::IsChannelEnabled() { return true; }

ErrorOr<bool> ReminderNotificationsWin::ConsumeLaunchTap() {
  return tap_relay_->ConsumeLaunchTap();
}

}  // namespace moodiary_native
