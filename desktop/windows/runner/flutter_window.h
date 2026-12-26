#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "tray_menu.h"
#include "win32_window.h"
#include "window_bridge.h"

inline constexpr wchar_t kMoodiaryRevealWindowMessage[] =
    L"cn.yooss.moodiary.revealWindow";

class FlutterWindow : public Win32Window {
 public:
  explicit FlutterWindow(const flutter::DartProject& project);
  ~FlutterWindow() override = default;

 protected:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window,
                         UINT message,
                         WPARAM wparam,
                         LPARAM lparam) noexcept override;

 private:
  void RevealPresentedWindow(HWND hwnd);

  flutter::DartProject project_;
  // Keep declared before host bridges so they detach before engine teardown.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  WindowBridge window_bridge_;
  TrayMenu tray_menu_;
  UINT reveal_message_ = 0;
  bool has_been_presented_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
