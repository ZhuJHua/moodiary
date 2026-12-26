#include "win_utils.h"

#include <objbase.h>

#include <cstdio>
#include <limits>
#include <utility>

namespace moodiary_native {

namespace {

constexpr wchar_t kDispatcherClassName[] = L"MoodiaryNativeUiDispatcherWindow";
std::mutex g_class_mutex;
int g_dispatcher_instances = 0;

HINSTANCE CurrentPluginModule() {
  HMODULE module = nullptr;
  GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                         GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                     reinterpret_cast<LPCWSTR>(&CurrentPluginModule), &module);
  return module ? module : GetModuleHandleW(nullptr);
}

}  // namespace

std::wstring Utf8ToWide(std::string_view utf8) {
  if (utf8.empty() ||
      utf8.size() > static_cast<size_t>((std::numeric_limits<int>::max)())) {
    return {};
  }
  const int src_len = static_cast<int>(utf8.size());
  const int wide_len =
      MultiByteToWideChar(CP_UTF8, 0, utf8.data(), src_len, nullptr, 0);
  if (wide_len <= 0) {
    return {};
  }
  std::wstring result(static_cast<size_t>(wide_len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), src_len, result.data(),
                      wide_len);
  return result;
}

std::string WideToUtf8(std::wstring_view wide) {
  if (wide.empty() ||
      wide.size() > static_cast<size_t>((std::numeric_limits<int>::max)())) {
    return {};
  }
  const int src_len = static_cast<int>(wide.size());
  const int utf8_len = WideCharToMultiByte(CP_UTF8, 0, wide.data(), src_len,
                                           nullptr, 0, nullptr, nullptr);
  if (utf8_len <= 0) {
    return {};
  }
  std::string result(static_cast<size_t>(utf8_len), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.data(), src_len, result.data(), utf8_len,
                      nullptr, nullptr);
  return result;
}

std::string FormatWin32Error(DWORD code) {
  LPWSTR buffer = nullptr;
  const DWORD flags = FORMAT_MESSAGE_ALLOCATE_BUFFER |
                      FORMAT_MESSAGE_FROM_SYSTEM |
                      FORMAT_MESSAGE_IGNORE_INSERTS;
  const DWORD count = FormatMessageW(
      flags, nullptr, code, MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT),
      reinterpret_cast<LPWSTR>(&buffer), 0, nullptr);
  std::string message;
  if (count > 0 && buffer != nullptr) {
    std::wstring_view view(buffer, count);
    while (!view.empty() &&
           (view.back() == L'\r' || view.back() == L'\n' ||
            view.back() == L' ')) {
      view.remove_suffix(1);
    }
    message = WideToUtf8(view);
  }
  if (buffer != nullptr) {
    LocalFree(buffer);
  }
  if (message.empty()) {
    return "Win32 error " + std::to_string(code);
  }
  return message;
}

std::string FormatHResult(HRESULT hr) {
  char hex[16] = {};
  std::snprintf(hex, sizeof(hex), "0x%08lX", static_cast<unsigned long>(hr));
  std::string detail = FormatWin32Error(static_cast<DWORD>(hr));
  if (detail.empty()) {
    return std::string("HRESULT ") + hex;
  }
  return std::string(hex) + ": " + detail;
}

HWND GetRootWindow(flutter::PluginRegistrarWindows* registrar) {
  if (registrar == nullptr) {
    return nullptr;
  }
  flutter::FlutterView* view = registrar->GetView();
  if (view == nullptr) {
    return nullptr;
  }
  HWND native_window = view->GetNativeWindow();
  if (native_window == nullptr) {
    return nullptr;
  }
  HWND root = GetAncestor(native_window, GA_ROOT);
  return root != nullptr ? root : native_window;
}

std::wstring XmlEscape(std::wstring_view input) {
  std::wstring out;
  out.reserve(input.size());
  for (wchar_t ch : input) {
    switch (ch) {
      case L'&':
        out.append(L"&amp;");
        break;
      case L'<':
        out.append(L"&lt;");
        break;
      case L'>':
        out.append(L"&gt;");
        break;
      case L'"':
        out.append(L"&quot;");
        break;
      case L'\'':
        out.append(L"&apos;");
        break;
      default:
        // Strip illegal XML 1.0 control characters.
        if (ch >= 0x20 || ch == L'\t' || ch == L'\n' || ch == L'\r') {
          out.push_back(ch);
        }
        break;
    }
  }
  return out;
}

ScopedComInit::ScopedComInit(DWORD coinit) {
  hr_ = CoInitializeEx(nullptr, coinit);
  should_uninit_ = SUCCEEDED(hr_);
}

ScopedComInit::~ScopedComInit() {
  if (should_uninit_) {
    CoUninitialize();
  }
}

ScopedClipboard::~ScopedClipboard() { Close(); }

bool ScopedClipboard::Open(HWND owner) {
  if (opened_) {
    return true;
  }
  for (int attempt = 0; attempt < 5; ++attempt) {
    if (OpenClipboard(owner)) {
      opened_ = true;
      return true;
    }
    Sleep(10);
  }
  return false;
}

void ScopedClipboard::Close() {
  if (opened_) {
    CloseClipboard();
    opened_ = false;
  }
}

ScopedGlobalLock::ScopedGlobalLock(HGLOBAL handle) : handle_(handle) {
  if (handle_ != nullptr) {
    ptr_ = GlobalLock(handle_);
  }
}

ScopedGlobalLock::~ScopedGlobalLock() {
  if (ptr_ != nullptr && handle_ != nullptr) {
    GlobalUnlock(handle_);
  }
}

std::shared_ptr<UiThreadDispatcher> UiThreadDispatcher::Create() {
  auto dispatcher =
      std::shared_ptr<UiThreadDispatcher>(new UiThreadDispatcher());
  dispatcher->InitWindow();
  return dispatcher;
}

UiThreadDispatcher::UiThreadDispatcher() : module_(CurrentPluginModule()) {
  std::lock_guard<std::mutex> lock(g_class_mutex);
  if (g_dispatcher_instances == 0) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.lpfnWndProc = &UiThreadDispatcher::WindowProc;
    wc.hInstance = module_;
    wc.lpszClassName = kDispatcherClassName;
    RegisterClassExW(&wc);
  }
  ++g_dispatcher_instances;
}

void UiThreadDispatcher::InitWindow() {
  CreateParam param{weak_from_this()};
  hwnd_ = CreateWindowExW(0, kDispatcherClassName, L"", 0, 0, 0, 0, 0,
                          HWND_MESSAGE, nullptr, module_, &param);
  if (hwnd_ != nullptr) {
    alive_ = true;
  }
}

UiThreadDispatcher::~UiThreadDispatcher() {
  Shutdown();
  std::lock_guard<std::mutex> lock(g_class_mutex);
  --g_dispatcher_instances;
  if (g_dispatcher_instances == 0) {
    UnregisterClassW(kDispatcherClassName, module_);
  }
}

void UiThreadDispatcher::Post(std::function<void()> task) {
  HWND target = nullptr;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!alive_ || hwnd_ == nullptr) {
      return;
    }
    queue_.push_back(std::move(task));
    target = hwnd_;
  }
  PostMessageW(target, kDispatchMessage, 0, 0);
}

void UiThreadDispatcher::Shutdown() {
  HWND target = nullptr;
  std::deque<std::function<void()>> dropped;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    alive_ = false;
    target = hwnd_;
    hwnd_ = nullptr;
    dropped.swap(queue_);
  }
  if (target != nullptr) {
    // WM_NCDESTROY deletes the GWLP_USERDATA weak_ptr holder synchronously.
    DestroyWindow(target);
  }
}

bool UiThreadDispatcher::IsAlive() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return alive_;
}

void UiThreadDispatcher::Drain() {
  for (;;) {
    std::function<void()> task;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (!alive_ || queue_.empty()) {
        return;
      }
      task = std::move(queue_.front());
      queue_.pop_front();
    }
    if (task) {
      task();
    }
  }
}

LRESULT CALLBACK UiThreadDispatcher::WindowProc(HWND hwnd, UINT message,
                                                WPARAM wparam, LPARAM lparam) {
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    if (cs != nullptr && cs->lpCreateParams != nullptr) {
      auto* param = reinterpret_cast<CreateParam*>(cs->lpCreateParams);
      auto* holder = new std::weak_ptr<UiThreadDispatcher>(param->weak_self);
      SetWindowLongPtrW(hwnd, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(holder));
    }
    return DefWindowProcW(hwnd, message, wparam, lparam);
  }
  if (message == kDispatchMessage) {
    auto* holder = reinterpret_cast<std::weak_ptr<UiThreadDispatcher>*>(
        GetWindowLongPtrW(hwnd, GWLP_USERDATA));
    if (holder != nullptr) {
      // Hold a strong reference across Drain() so re-entrant teardown during a
      // nested modal loop cannot destroy this object while Drain() is active.
      if (auto self = holder->lock()) {
        self->Drain();
      }
    }
    return 0;
  }
  if (message == WM_NCDESTROY) {
    auto* holder = reinterpret_cast<std::weak_ptr<UiThreadDispatcher>*>(
        GetWindowLongPtrW(hwnd, GWLP_USERDATA));
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, 0);
    delete holder;
    return DefWindowProcW(hwnd, message, wparam, lparam);
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

}  // namespace moodiary_native
