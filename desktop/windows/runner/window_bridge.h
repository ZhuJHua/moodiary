#ifndef RUNNER_WINDOW_BRIDGE_H_
#define RUNNER_WINDOW_BRIDGE_H_

#include <windows.h>

#include <flutter/binary_messenger.h>

#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "file_drop_target.h"
#include "window_events.g.h"

// Bridges desktop/pigeons/window_events.dart between Win32 and Flutter.
class WindowBridge final : public moodiary_desktop::WindowHost {
 public:
  WindowBridge();
  ~WindowBridge() override;

  WindowBridge(const WindowBridge&) = delete;
  WindowBridge& operator=(const WindowBridge&) = delete;

  void Attach(HWND window_hwnd,
              HWND content_hwnd,
              flutter::BinaryMessenger* messenger,
              std::function<void(bool)> on_set_appearance);
  void Detach();

  // Handles OS power, lock, session-end, and destroy notifications.
  std::optional<LRESULT> HandleMessage(HWND hwnd,
                                       UINT message,
                                       WPARAM wparam,
                                       LPARAM lparam);

  // moodiary_desktop::WindowHost:
  moodiary_desktop::ErrorOr<int64_t> Handle() override;
  moodiary_desktop::ErrorOr<flutter::EncodableList> WorkAreas() override;
  std::optional<moodiary_desktop::FlutterError> SetAppearance(
      bool dark) override;
  std::optional<moodiary_desktop::FlutterError> ExitAnswered() override;

 private:
  struct LifetimeState {
    bool alive = true;
  };

  void NotifySleep();
  void FlushForSessionEnd(HWND hwnd);
  static flutter::EncodableList ToEncodablePaths(
      const std::vector<std::string>& paths);

  HWND window_hwnd_ = nullptr;
  HWND content_hwnd_ = nullptr;
  flutter::BinaryMessenger* messenger_ = nullptr;
  std::function<void(bool)> on_set_appearance_;
  std::unique_ptr<moodiary_desktop::WindowEvents> events_;
  HPOWERNOTIFY power_notify_handle_ = nullptr;
  bool wts_registered_ = false;
  bool drop_registered_ = false;
  FileDropTarget* drop_target_ = nullptr;
  bool dart_events_ready_ = false;
  bool exit_pending_ = false;
  bool session_flush_in_progress_ = false;
  bool session_flush_done_ = false;
  std::shared_ptr<LifetimeState> lifetime_ =
      std::make_shared<LifetimeState>();
};

#endif  // RUNNER_WINDOW_BRIDGE_H_
