#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_

#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>

#include <flutter/plugin_registrar_windows.h>

#include <atomic>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <string_view>

namespace moodiary_native {

inline constexpr wchar_t kMoodiaryAumid[] = L"cn.yooss.moodiary";
inline constexpr wchar_t kMoodiaryToastGroup[] = L"moodiary_reminder";
inline constexpr wchar_t kRevealWindowMessageName[] =
    L"cn.yooss.moodiary.revealWindow";

std::wstring Utf8ToWide(std::string_view utf8);
std::string WideToUtf8(std::wstring_view wide);
std::string FormatWin32Error(DWORD code);
std::string FormatHResult(HRESULT hr);
HWND GetRootWindow(flutter::PluginRegistrarWindows* registrar);
std::wstring XmlEscape(std::wstring_view input);

template <typename T>
class ComPtr {
 public:
  ComPtr() = default;
  ~ComPtr() { Reset(); }

  ComPtr(const ComPtr&) = delete;
  ComPtr& operator=(const ComPtr&) = delete;

  ComPtr(ComPtr&& other) noexcept : ptr_(other.ptr_) { other.ptr_ = nullptr; }
  ComPtr& operator=(ComPtr&& other) noexcept {
    if (this != &other) {
      Reset();
      ptr_ = other.ptr_;
      other.ptr_ = nullptr;
    }
    return *this;
  }

  T* Get() const { return ptr_; }
  T* operator->() const { return ptr_; }
  explicit operator bool() const { return ptr_ != nullptr; }

  T** Put() {
    Reset();
    return &ptr_;
  }

  void Reset(T* ptr = nullptr) {
    if (ptr_ != nullptr) {
      ptr_->Release();
    }
    ptr_ = ptr;
  }

 private:
  T* ptr_ = nullptr;
};

class ScopedComInit {
 public:
  explicit ScopedComInit(DWORD coinit);
  ~ScopedComInit();

  ScopedComInit(const ScopedComInit&) = delete;
  ScopedComInit& operator=(const ScopedComInit&) = delete;

  HRESULT hr() const { return hr_; }
  bool ok() const { return SUCCEEDED(hr_) || hr_ == RPC_E_CHANGED_MODE; }
  bool changed_mode() const { return hr_ == RPC_E_CHANGED_MODE; }

 private:
  HRESULT hr_ = E_FAIL;
  bool should_uninit_ = false;
};

class ScopedClipboard {
 public:
  ScopedClipboard() = default;
  ~ScopedClipboard();

  ScopedClipboard(const ScopedClipboard&) = delete;
  ScopedClipboard& operator=(const ScopedClipboard&) = delete;

  bool Open(HWND owner = nullptr);
  void Close();
  bool is_open() const { return opened_; }

 private:
  bool opened_ = false;
};

class ScopedGlobalLock {
 public:
  explicit ScopedGlobalLock(HGLOBAL handle);
  ~ScopedGlobalLock();

  ScopedGlobalLock(const ScopedGlobalLock&) = delete;
  ScopedGlobalLock& operator=(const ScopedGlobalLock&) = delete;

  void* data() const { return ptr_; }
  explicit operator bool() const { return ptr_ != nullptr; }

 private:
  HGLOBAL handle_ = nullptr;
  void* ptr_ = nullptr;
};

// Marshals callbacks from background / WinRT threads back to the Flutter UI
// thread via a hidden message-only HWND.
class UiThreadDispatcher
    : public std::enable_shared_from_this<UiThreadDispatcher> {
 public:
  static std::shared_ptr<UiThreadDispatcher> Create();
  ~UiThreadDispatcher();

  UiThreadDispatcher(const UiThreadDispatcher&) = delete;
  UiThreadDispatcher& operator=(const UiThreadDispatcher&) = delete;

  void Post(std::function<void()> task);
  void Shutdown();
  bool IsAlive() const;

 private:
  struct CreateParam {
    std::weak_ptr<UiThreadDispatcher> weak_self;
  };

  UiThreadDispatcher();
  void InitWindow();
  void Drain();
  static LRESULT CALLBACK WindowProc(HWND hwnd, UINT message, WPARAM wparam,
                                     LPARAM lparam);

  static constexpr UINT kDispatchMessage = WM_APP + 1;

  mutable std::mutex mutex_;
  std::deque<std::function<void()>> queue_;
  HWND hwnd_ = nullptr;
  HINSTANCE module_ = nullptr;
  bool alive_ = false;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_WIN_UTILS_H_
