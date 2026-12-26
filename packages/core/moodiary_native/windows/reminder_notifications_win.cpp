#include "reminder_notifications_win.h"

#include "win_utils.h"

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
using winrt::Windows::Foundation::DateTime;
using winrt::Windows::Foundation::IInspectable;
using winrt::Windows::UI::Notifications::NotificationSetting;
using winrt::Windows::UI::Notifications::ScheduledToastNotification;
using winrt::Windows::UI::Notifications::ToastNotification;
using winrt::Windows::UI::Notifications::ToastNotificationManager;
using winrt::Windows::UI::Notifications::ToastNotifier;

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
  ULARGE_INTEGER ui = {};
  ui.LowPart = ft.dwLowDateTime;
  ui.HighPart = ft.dwHighDateTime;
  return ui.QuadPart;
}

std::wstring BuildToastXmlString(const std::string& title,
                                 const std::string& body) {
  const std::wstring escaped_title = XmlEscape(Utf8ToWide(title));
  const std::wstring escaped_body = XmlEscape(Utf8ToWide(body));
  std::wstring xml =
      L"<toast launch=\"action=reminder_tap\">"
      L"<visual><binding template=\"ToastGeneric\">"
      L"<text>";
  xml.append(escaped_title);
  xml.append(L"</text><text>");
  xml.append(escaped_body);
  xml.append(
      L"</text></binding></visual>"
      L"<audio src=\"ms-winsoundevent:Notification.Default\"/>"
      L"</toast>");
  return xml;
}

std::wstring BuildSlotTag(int64_t slot_id, int dart_weekday) {
  // WinRT toast tags are limited to 16 characters.
  wchar_t buf[17] = {};
  const unsigned long long masked =
      static_cast<unsigned long long>(slot_id) & 0xFFFFFFFFFFFFULL;
  std::swprintf(buf, sizeof(buf) / sizeof(buf[0]), L"r%012llx_%d", masked,
                dart_weekday);
  return std::wstring(buf);
}

std::optional<ToastNotifier> TryCreateToastNotifier() {
  try {
    return ToastNotificationManager::CreateToastNotifier(kMoodiaryAumid);
  } catch (...) {
    return std::nullopt;
  }
}

void ClearScheduledMoodiaryToasts(const ToastNotifier& notifier) {
  std::vector<ScheduledToastNotification> to_remove;
  try {
    auto scheduled = notifier.GetScheduledToastNotifications();
    for (const auto& item : scheduled) {
      if (item.Group() == kMoodiaryToastGroup) {
        to_remove.push_back(item);
      }
    }
  } catch (...) {
    return;
  }
  for (const auto& item : to_remove) {
    try {
      notifier.RemoveFromSchedule(item);
    } catch (...) {
    }
  }
}

void ClearDeliveredMoodiaryToasts() {
  try {
    ToastNotificationManager::History().RemoveGroup(kMoodiaryToastGroup,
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
    if (!relay) {
      return;
    }
    auto disp = relay->dispatcher.lock();
    if (!disp) {
      return;
    }
    disp->Post([weak_relay]() {
      auto locked_relay = weak_relay.lock();
      if (!locked_relay) {
        return;
      }
      HWND root = nullptr;
      ReminderNotificationsEvents* target_events = nullptr;
      {
        std::lock_guard<std::mutex> lock(locked_relay->mutex);
        if (locked_relay->registrar != nullptr) {
          root = GetRootWindow(locked_relay->registrar);
        }
        if (locked_relay->events != nullptr) {
          if (locked_relay->events_ready) {
            target_events = locked_relay->events;
          } else {
            locked_relay->pending_tap = true;
          }
        }
      }
      if (root != nullptr) {
        const UINT reveal_msg =
            RegisterWindowMessageW(kRevealWindowMessageName);
        if (reveal_msg != 0) {
          PostMessageW(root, reveal_msg, 0, 0);
        }
      }
      if (target_events != nullptr) {
        target_events->OnTap([]() {}, [](const FlutterError&) {});
      }
    });
  }

  bool ConsumeLaunchTap() {
    std::lock_guard<std::mutex> lock(mutex);
    events_ready = true;
    const bool had_pending = pending_tap;
    pending_tap = false;
    return had_pending;
  }

  void Invalidate() {
    std::lock_guard<std::mutex> lock(mutex);
    registrar = nullptr;
    events = nullptr;
    events_ready = false;
    pending_tap = false;
  }
};

// Serializes WinRT toast schedule / show operations on a single MTA worker
// thread so concurrent Dart updates never interleave and WinRT objects are
// released cleanly before winrt::uninit_apartment().
class ReminderNotificationsWin::SerialWorker {
 public:
  SerialWorker() : thread_([this]() { Run(); }) {}

  ~SerialWorker() {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      stopping_ = true;
    }
    cv_.notify_one();
    if (thread_.joinable()) {
      thread_.join();
    }
  }

  SerialWorker(const SerialWorker&) = delete;
  SerialWorker& operator=(const SerialWorker&) = delete;

  void Enqueue(std::function<void(std::vector<ToastNotification>&)> task) {
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (stopping_) {
        return;
      }
      tasks_.push_back(std::move(task));
    }
    cv_.notify_one();
  }

 private:
  void Run() {
    bool initialized = false;
    try {
      winrt::init_apartment(winrt::apartment_type::multi_threaded);
      initialized = true;
    } catch (const winrt::hresult_error&) {
    }

    std::vector<ToastNotification> active_toasts;
    for (;;) {
      std::function<void(std::vector<ToastNotification>&)> task;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        cv_.wait(lock, [&] { return stopping_ || !tasks_.empty(); });
        if (stopping_ && tasks_.empty()) {
          break;
        }
        task = std::move(tasks_.front());
        tasks_.pop_front();
      }
      if (task) {
        task(active_toasts);
      }
    }

    // Release all WinRT toast references before uninitializing the apartment.
    active_toasts.clear();
    if (initialized) {
      winrt::uninit_apartment();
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
    if (custom == nullptr || custom->type() != typeid(ReminderSlot)) {
      continue;
    }
    const auto& slot = std::any_cast<const ReminderSlot&>(*custom);
    SlotCopy copy;
    copy.id = slot.id();
    copy.hour = slot.hour();
    copy.minute = slot.minute();
    copy.title = slot.title();
    copy.body = slot.body();
    for (const auto& wd_val : slot.weekdays()) {
      if (std::holds_alternative<int32_t>(wd_val) ||
          std::holds_alternative<int64_t>(wd_val)) {
        const int wd = static_cast<int>(wd_val.LongValue());
        if (wd >= 1 && wd <= 7) {
          copy.weekdays.insert(wd);
        }
      }
    }
    if (!copy.weekdays.empty() && copy.hour >= 0 && copy.hour <= 23 &&
        copy.minute >= 0 && copy.minute <= 59) {
      slots.push_back(std::move(copy));
    }
  }

  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([slots = std::move(slots), weak_dispatcher, weak_relay,
                    result = std::move(result)](
                       std::vector<ToastNotification>&) mutable {
    std::optional<FlutterError> error;

    auto notifier = TryCreateToastNotifier();
    if (notifier.has_value()) {
      ClearScheduledMoodiaryToasts(*notifier);
      ClearDeliveredMoodiaryToasts();

      bool enabled = false;
      try {
        enabled = notifier->Setting() == NotificationSetting::Enabled;
      } catch (...) {
        enabled = false;
      }

      if (enabled && !slots.empty()) {
        SYSTEMTIME now_local = {};
        GetLocalTime(&now_local);
        FILETIME now_utc_ft = {};
        GetSystemTimeAsFileTime(&now_utc_ft);
        const ULONGLONG now_ticks = FileTimeToTicks(now_utc_ft);
        const ULONGLONG min_ticks = now_ticks + kMinScheduleLeadTicks;
        const ULONGLONG max_ticks = now_ticks + kScheduleHorizonTicks;

        for (const SlotCopy& slot : slots) {
          XmlDocument xml;
          try {
            xml.LoadXml(BuildToastXmlString(slot.title, slot.body));
          } catch (const winrt::hresult_error& e) {
            if (!error.has_value()) {
              error.emplace("schedule_failed", FormatHResult(e.code()));
            }
            continue;
          }

          std::set<int> scheduled_weekdays;
          for (int day_offset = 0; day_offset <= 7; ++day_offset) {
            std::tm local_tm = {};
            local_tm.tm_year = now_local.wYear - 1900;
            local_tm.tm_mon = now_local.wMonth - 1;
            local_tm.tm_mday = now_local.wDay + day_offset;
            local_tm.tm_hour = 12;
            local_tm.tm_min = 0;
            local_tm.tm_sec = 0;
            local_tm.tm_isdst = -1;
            if (std::mktime(&local_tm) == static_cast<std::time_t>(-1)) {
              continue;
            }
            const int dart_weekday =
                (local_tm.tm_wday == 0) ? 7 : local_tm.tm_wday;
            if (slot.weekdays.find(dart_weekday) == slot.weekdays.end() ||
                scheduled_weekdays.find(dart_weekday) !=
                    scheduled_weekdays.end()) {
              continue;
            }

            SYSTEMTIME candidate_local = {};
            candidate_local.wYear = static_cast<WORD>(local_tm.tm_year + 1900);
            candidate_local.wMonth = static_cast<WORD>(local_tm.tm_mon + 1);
            candidate_local.wDay = static_cast<WORD>(local_tm.tm_mday);
            candidate_local.wHour = static_cast<WORD>(slot.hour);
            candidate_local.wMinute = static_cast<WORD>(slot.minute);
            candidate_local.wSecond = 0;
            candidate_local.wMilliseconds = 0;

            SYSTEMTIME candidate_utc = {};
            if (!TzSpecificLocalTimeToSystemTime(nullptr, &candidate_local,
                                                 &candidate_utc)) {
              continue;
            }
            FILETIME candidate_ft = {};
            if (!SystemTimeToFileTime(&candidate_utc, &candidate_ft)) {
              continue;
            }
            const ULONGLONG candidate_ticks = FileTimeToTicks(candidate_ft);
            if (candidate_ticks < min_ticks || candidate_ticks > max_ticks) {
              continue;
            }

            try {
              const DateTime delivery_time =
                  winrt::clock::from_file_time(candidate_ft);
              ScheduledToastNotification scheduled(xml, delivery_time);
              const std::wstring tag = BuildSlotTag(slot.id, dart_weekday);
              scheduled.Tag(tag);
              scheduled.Id(tag);
              scheduled.Group(kMoodiaryToastGroup);
              notifier->AddToSchedule(scheduled);
              scheduled_weekdays.insert(dart_weekday);
            } catch (const winrt::hresult_error& e) {
              if (!error.has_value()) {
                error.emplace("schedule_failed", FormatHResult(e.code()));
              }
            } catch (...) {
            }
          }
        }
      }
    }

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([weak_relay, result = std::move(result),
                  error = std::move(error)]() mutable {
        if (auto relay = weak_relay.lock()) {
          std::lock_guard<std::mutex> lock(relay->mutex);
          if (relay->registrar == nullptr) {
            return;
          }
        } else {
          return;
        }
        result(std::move(error));
      });
    }
  });
}

void ReminderNotificationsWin::Clear(
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([weak_dispatcher, weak_relay, result = std::move(result)](
                       std::vector<ToastNotification>&) mutable {
    if (auto notifier = TryCreateToastNotifier()) {
      ClearScheduledMoodiaryToasts(*notifier);
    }
    ClearDeliveredMoodiaryToasts();

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([weak_relay, result = std::move(result)]() mutable {
        if (auto relay = weak_relay.lock()) {
          std::lock_guard<std::mutex> lock(relay->mutex);
          if (relay->registrar == nullptr) {
            return;
          }
        } else {
          return;
        }
        result(std::nullopt);
      });
    }
  });
}

void ReminderNotificationsWin::ShowTest(
    const std::string& title, const std::string& body,
    const std::string& channel_name,
    std::function<void(std::optional<FlutterError> reply)> result) {
  std::weak_ptr<UiThreadDispatcher> weak_dispatcher = dispatcher_;
  std::weak_ptr<TapRelay> weak_relay = tap_relay_;

  worker_->Enqueue([title, body, weak_dispatcher, weak_relay,
                    result = std::move(result)](
                       std::vector<ToastNotification>& active_toasts) mutable {
    std::optional<FlutterError> error;

    auto notifier = TryCreateToastNotifier();
    if (!notifier.has_value()) {
      error.emplace("toast_unavailable",
                    "Windows toast notifier is unavailable for AUMID.");
    } else {
      try {
        XmlDocument xml;
        xml.LoadXml(BuildToastXmlString(title, body));
        ToastNotification toast(xml);
        toast.Tag(L"test");
        toast.Group(kMoodiaryToastGroup);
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
    }

    if (auto disp = weak_dispatcher.lock()) {
      disp->Post([weak_relay, result = std::move(result),
                  error = std::move(error)]() mutable {
        if (auto relay = weak_relay.lock()) {
          std::lock_guard<std::mutex> lock(relay->mutex);
          if (relay->registrar == nullptr) {
            return;
          }
        } else {
          return;
        }
        result(std::move(error));
      });
    }
  });
}

ErrorOr<bool> ReminderNotificationsWin::IsChannelEnabled() { return true; }

ErrorOr<bool> ReminderNotificationsWin::ConsumeLaunchTap() {
  return tap_relay_->ConsumeLaunchTap();
}

}  // namespace moodiary_native
