#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <functional>
#include <memory>
#include <optional>
#include <string>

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
  struct TapRelay;
  class SerialWorker;

  std::unique_ptr<reminder_notifications::ReminderNotificationsEvents> events_;
  std::shared_ptr<TapRelay> tap_relay_;
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
  std::unique_ptr<SerialWorker> worker_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_NOTIFICATIONS_WIN_H_
