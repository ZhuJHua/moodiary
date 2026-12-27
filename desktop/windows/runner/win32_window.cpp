#include "win32_window.h"

#include <flutter_windows.h>

#include "resource.h"

namespace {

constexpr wchar_t kWindowClassName[] = L"CN_YOOSS_MOODIARY_DESKTOP_WINDOW";

int g_active_window_count = 0;
bool g_class_registered = false;

int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

HICON LoadAppIcon(HINSTANCE instance, int cx_metric, int cy_metric) {
  return static_cast<HICON>(::LoadImageW(
      instance, MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
      ::GetSystemMetrics(cx_metric), ::GetSystemMetrics(cy_metric),
      LR_DEFAULTCOLOR));
}

}  // namespace

Win32Window::Win32Window() {
  ++g_active_window_count;
}

Win32Window::~Win32Window() {
  --g_active_window_count;
  Destroy();
}

const wchar_t* Win32Window::WindowClassName() {
  return kWindowClassName;
}

bool Win32Window::Create(const std::wstring& title,
                         const Point& origin,
                         const Size& size) {
  Destroy();

  const HINSTANCE instance = ::GetModuleHandleW(nullptr);
  if (!g_class_registered) {
    HICON large_icon = LoadAppIcon(instance, SM_CXICON, SM_CYICON);
    if (!large_icon) {
      large_icon = ::LoadIconW(instance, MAKEINTRESOURCEW(IDI_APP_ICON));
    }
    HICON small_icon = LoadAppIcon(instance, SM_CXSMICON, SM_CYSMICON);

    WNDCLASSEXW wc{};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = Win32Window::WndProc;
    wc.hInstance = instance;
    wc.hIcon = large_icon;
    wc.hIconSm = small_icon ? small_icon : large_icon;
    wc.hCursor = ::LoadCursorW(nullptr, IDC_ARROW);
    wc.lpszClassName = kWindowClassName;
    ::RegisterClassExW(&wc);
    g_class_registered = true;
  }

  const POINT target = {static_cast<LONG>(origin.x),
                        static_cast<LONG>(origin.y)};
  const double scale =
      FlutterDesktopGetDpiForMonitor(
          ::MonitorFromPoint(target, MONITOR_DEFAULTTONEAREST)) /
      96.0;

  // Created hidden; Dart themes it, restores its bounds and shows it after the first frame.
  HWND window = ::CreateWindowW(
      kWindowClassName, title.c_str(), WS_OVERLAPPEDWINDOW,
      Scale(static_cast<int>(origin.x), scale),
      Scale(static_cast<int>(origin.y), scale),
      Scale(static_cast<int>(size.width), scale),
      Scale(static_cast<int>(size.height), scale), nullptr, nullptr, instance,
      this);
  return window && OnCreate();
}

LRESULT CALLBACK Win32Window::WndProc(HWND window,
                                      UINT message,
                                      WPARAM wparam,
                                      LPARAM lparam) noexcept {
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    ::SetWindowLongPtrW(window, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    auto* that = static_cast<Win32Window*>(cs->lpCreateParams);
    that->window_handle_ = window;
  } else if (auto* that = reinterpret_cast<Win32Window*>(
                 ::GetWindowLongPtrW(window, GWLP_USERDATA))) {
    return that->MessageHandler(window, message, wparam, lparam);
  }
  return ::DefWindowProcW(window, message, wparam, lparam);
}

LRESULT Win32Window::MessageHandler(HWND hwnd,
                                    UINT message,
                                    WPARAM wparam,
                                    LPARAM lparam) noexcept {
  switch (message) {
    case WM_DESTROY:
      window_handle_ = nullptr;
      child_content_ = nullptr;
      Destroy();
      if (quit_on_close_) ::PostQuitMessage(0);
      return 0;

    case WM_DPICHANGED: {
      const auto* rect = reinterpret_cast<const RECT*>(lparam);
      ::SetWindowPos(hwnd, nullptr, rect->left, rect->top,
                     rect->right - rect->left, rect->bottom - rect->top,
                     SWP_NOZORDER | SWP_NOACTIVATE);
      return 0;
    }

    case WM_SIZE:
      if (child_content_) {
        const RECT rect = GetClientArea();
        ::MoveWindow(child_content_, rect.left, rect.top,
                     rect.right - rect.left, rect.bottom - rect.top, TRUE);
      }
      return 0;

    case WM_ACTIVATE:
      if (child_content_) ::SetFocus(child_content_);
      return 0;
  }
  return ::DefWindowProcW(hwnd, message, wparam, lparam);
}

void Win32Window::Destroy() {
  if (window_handle_) {
    HWND handle = window_handle_;
    window_handle_ = nullptr;
    ::DestroyWindow(handle);
  }
  OnDestroy();
  if (g_active_window_count == 0 && g_class_registered) {
    ::UnregisterClassW(kWindowClassName, ::GetModuleHandleW(nullptr));
    g_class_registered = false;
  }
}

void Win32Window::SetChildContent(HWND content) {
  child_content_ = content;
  ::SetParent(content, window_handle_);
  const RECT frame = GetClientArea();
  ::MoveWindow(content, frame.left, frame.top, frame.right - frame.left,
               frame.bottom - frame.top, TRUE);
  ::SetFocus(child_content_);
}

RECT Win32Window::GetClientArea() const {
  RECT frame{};
  ::GetClientRect(window_handle_, &frame);
  return frame;
}
