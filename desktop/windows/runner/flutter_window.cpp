#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project),
      reveal_message_(::RegisterWindowMessageW(kRevealWindowMessage)) {}

FlutterWindow::~FlutterWindow() {
  // Tear down the HWND before member destructors destroy flutter_controller_,
  // so WM_PARENTNOTIFY cannot re-enter a half-destroyed controller.
  Destroy();
}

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

  window_bridge_.Attach(GetHandle(), GetChildContent(),
                        flutter_controller_->engine()->messenger());
  return true;
}

void FlutterWindow::OnDestroy() {
  // Detach while the engine and messenger are still attached.
  window_bridge_.Detach();
  flutter_controller_.reset();
  Win32Window::OnDestroy();
}

void FlutterWindow::RevealPresentedWindow(HWND hwnd) {
  if (!has_been_presented_) return;
  ::ShowWindow(hwnd, ::IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
  ::SetForegroundWindow(hwnd);
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd,
                                      UINT message,
                                      WPARAM wparam,
                                      LPARAM lparam) noexcept {
  if (message == reveal_message_) {
    RevealPresentedWindow(hwnd);
    return 0;
  }

  if (message == WM_WINDOWPOSCHANGED &&
      (reinterpret_cast<const WINDOWPOS*>(lparam)->flags & SWP_SHOWWINDOW)) {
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
  if (message == WM_FONTCHANGE && flutter_controller_) {
    flutter_controller_->engine()->ReloadSystemFonts();
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
