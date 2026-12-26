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

class WindowBridge final : public moodiary_desktop::WindowHost {
 public:
  WindowBridge() = default;
  ~WindowBridge() override { Detach(); }

  WindowBridge(const WindowBridge&) = delete;
  WindowBridge& operator=(const WindowBridge&) = delete;

  void Attach(HWND window_hwnd,
              HWND content_hwnd,
              flutter::BinaryMessenger* messenger,
              std::function<void(bool)> on_set_appearance);
  void Detach();

  std::optional<LRESULT> HandleMessage(HWND hwnd,
                                       UINT message,
                                       WPARAM wparam,
                                       LPARAM lparam);

  moodiary_desktop::ErrorOr<int64_t> Handle() override;
  moodiary_desktop::ErrorOr<flutter::EncodableList> WorkAreas() override;
  std::optional<moodiary_desktop::FlutterError> SetAppearance(
      bool dark) override;
  std::optional<moodiary_desktop::FlutterError> ExitAnswered() override;

 private:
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
  bool session_flush_in_progress_ = false;
  bool session_flush_done_ = false;
  std::shared_ptr<bool> alive_ = std::make_shared<bool>(true);
};

#endif  // RUNNER_WINDOW_BRIDGE_H_
