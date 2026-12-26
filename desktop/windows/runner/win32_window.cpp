#include "win32_window.h"

#include <dwmapi.h>
#include <flutter_windows.h>

#include "resource.h"

namespace {

constexpr DWORD kDwmwaUseImmersiveDarkMode = 20;
constexpr DWORD kDwmwaUseImmersiveDarkModeBefore20H1 = 19;
constexpr wchar_t kWindowClassName[] = L"CN_YOOSS_MOODIARY_DESKTOP_WINDOW";
constexpr wchar_t kThemeRegKey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
constexpr COLORREF kDarkCanvasColor = RGB(17, 17, 17);
constexpr COLORREF kLightCanvasColor = RGB(255, 255, 255);

int g_active_window_count = 0;
bool g_class_registered = false;

int Scale(int source, double scale_factor) {
  return static_cast<int>(source * scale_factor);
}

// PerMonitor V1 fallback for non-client DPI scaling on older Windows 10 builds.
void EnableFullDpiSupportIfAvailable(HWND hwnd) {
  HMODULE user32 = ::LoadLibraryW(L"User32.dll");
  if (!user32) return;
  using Fn = BOOL(__stdcall*)(HWND);
  if (auto fn = reinterpret_cast<Fn>(
          ::GetProcAddress(user32, "EnableNonClientDpiScaling"))) {
    fn(hwnd);
  }
  ::FreeLibrary(user32);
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

bool Win32Window::IsSystemDarkMode() {
  DWORD light_mode = 1;
  DWORD size = sizeof(light_mode);
  return ::RegGetValueW(HKEY_CURRENT_USER, kThemeRegKey, L"AppsUseLightTheme",
                        RRF_RT_REG_DWORD, nullptr, &light_mode, &size) ==
             ERROR_SUCCESS &&
         light_mode == 0;
}

void Win32Window::ApplyDarkMode(HWND window, bool dark) {
  if (!window) return;
  const BOOL enable = dark ? TRUE : FALSE;
  if (FAILED(::DwmSetWindowAttribute(window, kDwmwaUseImmersiveDarkMode,
                                     &enable, sizeof(enable)))) {
    ::DwmSetWindowAttribute(window, kDwmwaUseImmersiveDarkModeBefore20H1,
                            &enable, sizeof(enable));
  }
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
    // Match system theme before first paint; window_manager replaces it later.
    wc.hbrBackground = ::CreateSolidBrush(
        IsSystemDarkMode() ? kDarkCanvasColor : kLightCanvasColor);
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

  // Created hidden (no WS_VISIBLE); Dart reveals after restoring bounds and first frame.
  HWND window = ::CreateWindowW(
      kWindowClassName, title.c_str(), WS_OVERLAPPEDWINDOW,
      Scale(static_cast<int>(origin.x), scale),
      Scale(static_cast<int>(origin.y), scale),
      Scale(static_cast<int>(size.width), scale),
      Scale(static_cast<int>(size.height), scale), nullptr, nullptr, instance,
      this);
  if (!window) return false;

  UpdateTheme(window);
  return OnCreate();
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
    EnableFullDpiSupportIfAvailable(window);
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

    case WM_DWMCOLORIZATIONCOLORCHANGED:
      if (!appearance_overridden_) UpdateTheme(hwnd);
      return 0;
  }
  return ::DefWindowProcW(hwnd, message, wparam, lparam);
}

void Win32Window::Destroy() {
  OnDestroy();
  if (window_handle_) {
    ::DestroyWindow(window_handle_);
    window_handle_ = nullptr;
  }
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

void Win32Window::SetAppearance(bool dark) {
  appearance_overridden_ = true;
  ApplyDarkMode(window_handle_, dark);
}

void Win32Window::UpdateTheme(HWND window) {
  ApplyDarkMode(window, IsSystemDarkMode());
}
