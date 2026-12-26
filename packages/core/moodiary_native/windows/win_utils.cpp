#include "win_utils.h"

#include <objbase.h>

#include <cstdio>
#include <cstring>
#include <cwchar>
#include <limits>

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
  if (wide_len <= 0) return {};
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
  if (utf8_len <= 0) return {};
  std::string result(static_cast<size_t>(utf8_len), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.data(), src_len, result.data(), utf8_len,
                      nullptr, nullptr);
  return result;
}

std::string FormatWin32Error(DWORD code) {
  LPWSTR buffer = nullptr;
  const DWORD count = FormatMessageW(
      FORMAT_MESSAGE_ALLOCATE_BUFFER | FORMAT_MESSAGE_FROM_SYSTEM |
          FORMAT_MESSAGE_IGNORE_INSERTS,
      nullptr, code, MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT),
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
  if (buffer != nullptr) LocalFree(buffer);
  return message.empty() ? "Win32 error " + std::to_string(code) : message;
}

std::string FormatHResult(HRESULT hr) {
  char hex[16];
  std::snprintf(hex, sizeof(hex), "0x%08lX", static_cast<unsigned long>(hr));
  return std::string(hex) + ": " + FormatWin32Error(static_cast<DWORD>(hr));
}

HWND GetRootWindow(flutter::PluginRegistrarWindows* registrar) {
  auto* view = registrar ? registrar->GetView() : nullptr;
  HWND hwnd = view ? view->GetNativeWindow() : nullptr;
  if (!hwnd) return nullptr;
  HWND root = GetAncestor(hwnd, GA_ROOT);
  return root ? root : hwnd;
}

UINT HtmlClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"HTML Format");
  return format;
}

bool SetClipboardBytes(UINT format, const void* data, size_t size) {
  if (!data || size == 0) return false;
  HGLOBAL handle = GlobalAlloc(GMEM_MOVEABLE, size);
  if (!handle) return false;
  {
    ScopedGlobalLock lock(handle);
    if (!lock) {
      GlobalFree(handle);
      return false;
    }
    std::memcpy(lock.data(), data, size);
  }
  if (!SetClipboardData(format, handle)) {
    GlobalFree(handle);
    return false;
  }
  return true;
}

std::optional<std::wstring> ReadClipboardText() {
  if (!IsClipboardFormatAvailable(CF_UNICODETEXT)) return std::nullopt;
  HGLOBAL handle = GetClipboardData(CF_UNICODETEXT);
  const size_t alloc_size = handle ? GlobalSize(handle) : 0;
  ScopedGlobalLock lock(handle);
  if (!lock || alloc_size < sizeof(wchar_t)) return std::nullopt;
  const auto* chars = static_cast<const wchar_t*>(lock.data());
  return std::wstring(chars, wcsnlen(chars, alloc_size / sizeof(wchar_t)));
}

ScopedComInit::ScopedComInit(DWORD coinit)
    : hr_(CoInitializeEx(nullptr, coinit)), should_uninit_(SUCCEEDED(hr_)) {}

ScopedComInit::~ScopedComInit() {
  if (should_uninit_) CoUninitialize();
}

bool ScopedClipboard::Open(HWND owner) {
  if (opened_) return true;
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

std::shared_ptr<UiThreadDispatcher> UiThreadDispatcher::Create() {
  auto disp = std::shared_ptr<UiThreadDispatcher>(new UiThreadDispatcher());
  auto weak = disp->weak_from_this();
  disp->hwnd_ = CreateWindowExW(0, kDispatcherClassName, L"", 0, 0, 0, 0, 0,
                                HWND_MESSAGE, nullptr, disp->module_, &weak);
  return disp;
}

UiThreadDispatcher::UiThreadDispatcher() : module_(CurrentPluginModule()) {
  std::lock_guard<std::mutex> lock(g_class_mutex);
  if (g_dispatcher_instances++ == 0) {
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.lpfnWndProc = &UiThreadDispatcher::WindowProc;
    wc.hInstance = module_;
    wc.lpszClassName = kDispatcherClassName;
    RegisterClassExW(&wc);
  }
}

UiThreadDispatcher::~UiThreadDispatcher() {
  Shutdown();
  std::lock_guard<std::mutex> lock(g_class_mutex);
  if (--g_dispatcher_instances == 0) {
    UnregisterClassW(kDispatcherClassName, module_);
  }
}

void UiThreadDispatcher::Post(std::function<void()> task) {
  HWND target = nullptr;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!hwnd_) return;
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
    target = std::exchange(hwnd_, nullptr);
    dropped.swap(queue_);
  }
  // WM_NCDESTROY deletes the GWLP_USERDATA weak_ptr holder synchronously.
  if (target) DestroyWindow(target);
}

void UiThreadDispatcher::Drain() {
  for (;;) {
    std::function<void()> task;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (!hwnd_ || queue_.empty()) return;
      task = std::move(queue_.front());
      queue_.pop_front();
    }
    if (task) task();
  }
}

LRESULT CALLBACK UiThreadDispatcher::WindowProc(HWND hwnd, UINT message,
                                                WPARAM wparam, LPARAM lparam) {
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    if (cs && cs->lpCreateParams) {
      auto* weak =
          reinterpret_cast<std::weak_ptr<UiThreadDispatcher>*>(cs->lpCreateParams);
      SetWindowLongPtrW(
          hwnd, GWLP_USERDATA,
          reinterpret_cast<LONG_PTR>(new std::weak_ptr<UiThreadDispatcher>(*weak)));
    }
    return DefWindowProcW(hwnd, message, wparam, lparam);
  }
  auto* holder = reinterpret_cast<std::weak_ptr<UiThreadDispatcher>*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (message == kDispatchMessage) {
    // Lock across Drain() so re-entrant teardown during modal loops cannot UAF.
    if (auto self = holder ? holder->lock() : nullptr) {
      self->Drain();
    }
    return 0;
  }
  if (message == WM_NCDESTROY) {
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, 0);
    delete holder;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

}  // namespace moodiary_native
