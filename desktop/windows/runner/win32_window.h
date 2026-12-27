#ifndef RUNNER_WIN32_WINDOW_H_
#define RUNNER_WIN32_WINDOW_H_

#include <windows.h>

class Win32Window {
 public:
  virtual ~Win32Window() = default;

  static const wchar_t* WindowClassName();

  bool Create(const wchar_t* title);
  void Destroy();
  void SetChildContent(HWND content);
  HWND GetHandle() const { return window_handle_; }
  HWND GetChildContent() const { return child_content_; }
  RECT GetClientArea() const;

 protected:
  virtual LRESULT MessageHandler(HWND window,
                                 UINT message,
                                 WPARAM wparam,
                                 LPARAM lparam) noexcept;
  virtual bool OnCreate() = 0;
  virtual void OnDestroy() = 0;

 private:
  static LRESULT CALLBACK WndProc(HWND window,
                                  UINT message,
                                  WPARAM wparam,
                                  LPARAM lparam) noexcept;

  HWND window_handle_ = nullptr;
  HWND child_content_ = nullptr;
};

#endif  // RUNNER_WIN32_WINDOW_H_
