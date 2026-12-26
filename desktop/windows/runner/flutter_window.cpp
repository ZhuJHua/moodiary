#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project),
      reveal_message_(::RegisterWindowMessageW(kMoodiaryRevealWindowMessage)) {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) return false;

  const RECT frame = GetClientArea();
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Stay hidden during startup until Dart restores bounds and rasterizes frame 1.
  auto* messenger = flutter_controller_->engine()->messenger();
  window_bridge_.Attach(GetHandle(), GetChildContent(), messenger,
                        [this](bool dark) { SetAppearance(dark); });
  tray_menu_.Attach(messenger);
  return true;
}

void FlutterWindow::OnDestroy() {
  // Detach host bridges while the engine and messenger are still attached.
  tray_menu_.Detach();
  window_bridge_.Detach();
  flutter_controller_.reset();
  Win32Window::OnDestroy();
}

void FlutterWindow::RevealPresentedWindow(HWND hwnd) {
  if (!hwnd || !::IsWindow(hwnd)) return;
  if (!has_been_presented_ && !::IsWindowVisible(hwnd)) return;
  if (!::IsWindowVisible(hwnd)) ::ShowWindow(hwnd, SW_SHOW);
  if (::IsIconic(hwnd)) ::ShowWindow(hwnd, SW_RESTORE);
  ::SetForegroundWindow(hwnd);
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd,
                                      UINT message,
                                      WPARAM wparam,
                                      LPARAM lparam) noexcept {
  if (reveal_message_ != 0 && message == reveal_message_) {
    RevealPresentedWindow(hwnd);
    return 0;
  }

  if (message == WM_SHOWWINDOW && wparam == TRUE) {
    has_been_presented_ = true;
  } else if (message == WM_WINDOWPOSCHANGED && lparam != 0 &&
             (reinterpret_cast<const WINDOWPOS*>(lparam)->flags &
              SWP_SHOWWINDOW) != 0) {
    has_been_presented_ = true;
  }

  if (auto res = window_bridge_.HandleMessage(hwnd, message, wparam, lparam)) {
    return *res;
  }
  if (flutter_controller_) {
    if (auto res = flutter_controller_->HandleTopLevelWindowProc(
            hwnd, message, wparam, lparam)) {
      return *res;
    }
  }
  if (message == WM_FONTCHANGE && flutter_controller_ &&
      flutter_controller_->engine()) {
    flutter_controller_->engine()->ReloadSystemFonts();
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
