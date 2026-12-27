#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <ctime>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "reminder_notifications.g.h"

namespace moodiary_native {

class UiThreadDispatcher;

class ReminderNotificationsWin
    : public reminder_notifications::ReminderNotificationsApi {
 public:
  ReminderNotificationsWin(flutter::PluginRegistrarWindows* registrar,
                           std::shared_ptr<UiThreadDispatcher> dispatcher);
  ~ReminderNotificationsWin() override;

  void SetSchedule(
      const reminder_notifications::ReminderSchedule& schedule,
      std::function<void(std::optional<reminder_notifications::FlutterError>
                             reply)>
          result) override;
  void Clear(
      std::function<void(std::optional<reminder_notifications::FlutterError>
                             reply)>
          result) override;
  void ShowTest(
      const std::string& title, const std::string& body,
      const std::string& channel_name,
      std::function<void(std::optional<reminder_notifications::FlutterError>
                             reply)>
          result) override;
  reminder_notifications::ErrorOr<bool> IsChannelEnabled() override;
  reminder_notifications::ErrorOr<bool> ConsumeLaunchTap() override;

 private:
  class SerialWorker;

  struct PlannedToast {
    std::time_t at;
    std::string title;
    std::string body;
    bool operator==(const PlannedToast&) const = default;
  };

  void HandleTap();
  static std::vector<PlannedToast> PlanToasts(
      const flutter::EncodableList& slots);
  // Replaces every scheduled and delivered reminder; runs on the worker.
  std::optional<reminder_notifications::FlutterError> ApplySchedule(
      const flutter::EncodableList& slots);
  // Runs `task` on the worker and replies on the UI thread.
  void RunToastTask(
      std::function<std::optional<reminder_notifications::FlutterError>()> task,
      std::function<void(std::optional<reminder_notifications::FlutterError>
                             reply)>
          result);

  flutter::PluginRegistrarWindows* registrar_;
  std::unique_ptr<reminder_notifications::ReminderNotificationsEvents> events_;
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
  // Only the worker reads or writes this; the worker is joined before it dies.
  std::optional<std::vector<PlannedToast>> applied_;
  std::unique_ptr<SerialWorker> worker_;
  int window_proc_id_ = -1;
  bool events_ready_ = false;
  bool pending_tap_ = false;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_
