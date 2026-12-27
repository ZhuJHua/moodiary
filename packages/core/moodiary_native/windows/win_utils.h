#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_

#include <windows.h>

#include <objbase.h>
#include <wrl/client.h>

#include <flutter/plugin_registrar_windows.h>

#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <string_view>

namespace moodiary_native {

using Microsoft::WRL::ComPtr;

inline constexpr wchar_t kMoodiaryAumid[] = L"cn.yooss.moodiary";

std::wstring Utf8ToWide(std::string_view utf8);
std::string WideToUtf8(std::wstring_view wide);
std::string FormatWin32Error(DWORD code);
std::string FormatHResult(HRESULT hr);
HWND GetRootWindow(flutter::PluginRegistrarWindows* registrar);

UINT HtmlClipboardFormat();
bool SetClipboardBytes(UINT format, const void* data, size_t size);
std::optional<std::wstring> ReadClipboardText();

// Joins the current worker thread to the MTA.
class ScopedComInit {
 public:
  ScopedComInit() { CoInitializeEx(nullptr, COINIT_MULTITHREADED); }
  ~ScopedComInit() { CoUninitialize(); }

  ScopedComInit(const ScopedComInit&) = delete;
  ScopedComInit& operator=(const ScopedComInit&) = delete;
};

class ScopedClipboard {
 public:
  ScopedClipboard() = default;
  ~ScopedClipboard() { Close(); }

  ScopedClipboard(const ScopedClipboard&) = delete;
  ScopedClipboard& operator=(const ScopedClipboard&) = delete;

  bool Open(HWND owner = nullptr);
  void Close();

 private:
  bool opened_ = false;
};

class ScopedGlobalLock {
 public:
  explicit ScopedGlobalLock(HGLOBAL handle)
      : handle_(handle), ptr_(handle ? GlobalLock(handle) : nullptr) {}
  ~ScopedGlobalLock() {
    if (ptr_) GlobalUnlock(handle_);
  }

  ScopedGlobalLock(const ScopedGlobalLock&) = delete;
  ScopedGlobalLock& operator=(const ScopedGlobalLock&) = delete;

  void* data() const { return ptr_; }
  explicit operator bool() const { return ptr_ != nullptr; }

 private:
  HGLOBAL handle_ = nullptr;
  void* ptr_ = nullptr;
};

// Marshals callbacks from background / WinRT threads back to the UI thread
// via a hidden message-only HWND. Shutdown() drops pending and later tasks, so
// a task may use its plugin object.
class UiThreadDispatcher
    : public std::enable_shared_from_this<UiThreadDispatcher> {
 public:
  UiThreadDispatcher();

  UiThreadDispatcher(const UiThreadDispatcher&) = delete;
  UiThreadDispatcher& operator=(const UiThreadDispatcher&) = delete;

  void Post(std::function<void()> task);
  void Shutdown();

 private:
  void Drain();
  static LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wparam,
                                     LPARAM lparam);

  std::mutex mutex_;
  std::deque<std::function<void()>> queue_;
  HWND hwnd_ = nullptr;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_
