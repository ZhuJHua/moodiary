#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project),
      reveal_message_(::RegisterWindowMessageW(kMoodiaryRevealWindowMessage)) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here matches the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Keep the window hidden during startup: Dart's presentDesktopWindow restores
  // bounds, rasterizes the first frame, and reveals via window_manager.
  window_bridge_.Attach(
      GetHandle(), GetChildContent(), flutter_controller_->engine()->messenger(),
      [this](bool dark) { SetAppearance(dark); });
  tray_menu_.Attach(flutter_controller_->engine()->messenger());

  return true;
}

void FlutterWindow::OnDestroy() {
  tray_menu_.Detach();
  window_bridge_.Detach();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::RevealPresentedWindow(HWND hwnd) {
  if (!hwnd || !::IsWindow(hwnd)) {
    return;
  }
  if (!has_been_presented_ && !::IsWindowVisible(hwnd)) {
    return;
  }
  if (!::IsWindowVisible(hwnd)) {
    ::ShowWindow(hwnd, SW_SHOW);
  }
  if (::IsIconic(hwnd)) {
    ::ShowWindow(hwnd, SW_RESTORE);
  }
  ::SetForegroundWindow(hwnd);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd,
                              UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (reveal_message_ != 0 && message == reveal_message_) {
    RevealPresentedWindow(hwnd);
    return 0;
  }

  if (message == WM_SHOWWINDOW && wparam == TRUE) {
    has_been_presented_ = true;
  } else if (message == WM_WINDOWPOSCHANGED && lparam != 0) {
    const auto* pos = reinterpret_cast<const WINDOWPOS*>(lparam);
    if ((pos->flags & SWP_SHOWWINDOW) != 0) {
      has_been_presented_ = true;
    }
  }

  if (std::optional<LRESULT> bridge_result =
          window_bridge_.HandleMessage(hwnd, message, wparam, lparam)) {
    return *bridge_result;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
