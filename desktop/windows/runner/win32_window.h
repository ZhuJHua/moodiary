#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

#include <string>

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

  static const wchar_t* WindowClassName();
  static bool IsSystemDarkMode();
  static void ApplyDarkMode(HWND window, bool dark);

  bool Create(const std::wstring& title, const Point& origin, const Size& size);
  void Destroy();
  void SetChildContent(HWND content);
  HWND GetHandle() const { return window_handle_; }
  HWND GetChildContent() const { return child_content_; }
  void SetAppearance(bool dark);
  void SetQuitOnClose(bool quit_on_close) { quit_on_close_ = quit_on_close; }
  RECT GetClientArea() const;

 protected:
  virtual LRESULT MessageHandler(HWND window,
                                 UINT message,
                                 WPARAM wparam,
                                 LPARAM lparam) noexcept;
  virtual bool OnCreate() { return true; }
  virtual void OnDestroy() {}

 private:
  static LRESULT CALLBACK WndProc(HWND window,
                                  UINT message,
                                  WPARAM wparam,
                                  LPARAM lparam) noexcept;
  static void UpdateTheme(HWND window);

  bool quit_on_close_ = false;
  bool appearance_overridden_ = false;
  HWND window_handle_ = nullptr;
  HWND child_content_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_
