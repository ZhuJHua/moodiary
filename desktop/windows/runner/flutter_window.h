#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "tray_menu.h"
#include "win32_window.h"
#include "window_bridge.h"

inline constexpr const wchar_t kMoodiaryRevealWindowMessage[] =
    L"cn.yooss.moodiary.revealWindow";

// A window that hosts the Moodiary Flutter view and native desktop bridge.
class FlutterWindow : public Win32Window {
 public:
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window,
                         UINT const message,
                         WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void RevealPresentedWindow(HWND hwnd);

  flutter::DartProject project_;
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  WindowBridge window_bridge_;
  TrayMenu tray_menu_;
  UINT reveal_message_ = 0;
  bool has_been_presented_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
