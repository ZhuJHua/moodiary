#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

#include <functional>
#include <memory>
#include <string>

// A class abstraction for a high DPI-aware Win32 Window. Intended to be
// inherited from by classes that wish to specialize with custom
// rendering and input handling.
class Win32Window {
 public:
  struct Point {
    unsigned int x;
    unsigned int y;
    Point(unsigned int x, unsigned int y) : x(x), y(y) {}
  };

  struct Size {
    unsigned int width;
    unsigned int height;
    Size(unsigned int width, unsigned int height)
        : width(width), height(height) {}
  };

  Win32Window();
  virtual ~Win32Window();

  // Returns the dedicated Win32 window class name used by Moodiary.
  static const wchar_t* WindowClassName();

  // Returns true when Windows AppsUseLightTheme indicates dark mode.
  static bool IsSystemDarkMode();

  // Applies DWMWA_USE_IMMERSIVE_DARK_MODE (20, falling back to 19).
  static void ApplyDarkMode(HWND window, bool dark);

  // Creates a hidden win32 window with |title| that is positioned and sized
  // using |origin| and |size|. The window remains hidden until shown later.
  bool Create(const std::wstring& title, const Point& origin, const Size& size);

  // Show the current window. Returns true if the window was successfully shown.
  bool Show();

  // Release OS resources associated with window.
  void Destroy();

  // Inserts |content| into the window tree.
  void SetChildContent(HWND content);

  // Returns the backing Window handle. Returns nullptr if destroyed.
  HWND GetHandle();

  // Returns the hosted child content handle, if any.
  HWND GetChildContent() const;

  // Sets explicit dark/light frame appearance, overriding system theme sync.
  void SetAppearance(bool dark);

  // If true, closing this window will quit the application.
  void SetQuitOnClose(bool quit_on_close);

  // Return a RECT representing the bounds of the current client area.
  RECT GetClientArea();

 protected:
  // Processes and routes salient window messages.
  virtual LRESULT MessageHandler(HWND window,
                                 UINT const message,
                                 WPARAM const wparam,
                                 LPARAM const lparam) noexcept;

  // Called when Create is called, allowing subclass window-related setup.
  virtual bool OnCreate();

  // Called when Destroy is called.
  virtual void OnDestroy();

 private:
  friend class WindowClassRegistrar;

  static LRESULT CALLBACK WndProc(HWND const window,
                                  UINT const message,
                                  WPARAM const wparam,
                                  LPARAM const lparam) noexcept;

  static Win32Window* GetThisFromHandle(HWND const window) noexcept;

  // Updates the window frame's dark mode from the system theme.
  static void UpdateTheme(HWND const window);

  bool quit_on_close_ = false;
  bool appearance_overridden_ = false;

  // Window handle for top-level window.
  HWND window_handle_ = nullptr;

  // Window handle for hosted content.
  HWND child_content_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_
