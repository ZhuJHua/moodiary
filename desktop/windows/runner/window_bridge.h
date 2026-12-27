#ifndef RUNNER_WINDOW_BRIDGE_H_
#define RUNNER_WINDOW_BRIDGE_H_

#include <windows.h>

#include <flutter/binary_messenger.h>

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
              flutter::BinaryMessenger* messenger);
  void Detach();

  std::optional<LRESULT> HandleMessage(HWND hwnd,
                                       UINT message,
                                       WPARAM wparam,
                                       LPARAM lparam);

  moodiary_desktop::ErrorOr<int64_t> Handle() override;
  std::optional<moodiary_desktop::FlutterError> ExitAnswered() override;

 private:
  void NotifySleep();
  void FlushForSessionEnd(HWND hwnd);
  void OnFileDrag(FileDropPhase phase,
                  double x,
                  double y,
                  const std::vector<std::string>& paths);

  HWND window_hwnd_ = nullptr;
  flutter::BinaryMessenger* messenger_ = nullptr;
  std::unique_ptr<moodiary_desktop::WindowEvents> events_;
  HPOWERNOTIFY power_notify_handle_ = nullptr;
  // False once detached, so it also guards events_.
  bool dart_events_ready_ = false;
};

#endif  // RUNNER_WINDOW_BRIDGE_H_
