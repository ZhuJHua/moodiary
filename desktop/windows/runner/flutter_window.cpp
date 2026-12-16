#include "flutter_window.h"

#include <flutter_windows.h>
#include <ole2.h>
#include <shellapi.h>
#include <wrl/implements.h>

#include <filesystem>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr DWORD kSessionFlushTimeoutMs = 3000;

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return {};
  const int needed = WideCharToMultiByte(
      CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
      nullptr, 0, nullptr, nullptr);
  if (needed <= 0) return {};
  std::string out(static_cast<size_t>(needed), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                      out.data(), needed, nullptr, nullptr);
  return out;
}

flutter::EncodableList ReadPaths(HDROP drop) {
  const UINT count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
  flutter::EncodableList paths;
  paths.reserve(count);
  for (UINT i = 0; i < count; ++i) {
    const UINT length = DragQueryFileW(drop, i, nullptr, 0);
    if (length == 0) continue;
    std::wstring buffer(length + 1, L'\0');
    const UINT copied = DragQueryFileW(drop, i, buffer.data(), length + 1);
    if (copied > 0) {
      buffer.resize(copied);
      paths.emplace_back(WideToUtf8(buffer));
    }
  }
  return paths;
}

// OLE delivers screen pixels. The Flutter view uses logical client coordinates.
class FileDropTarget final
    : public Microsoft::WRL::RuntimeClass<
          Microsoft::WRL::RuntimeClassFlags<Microsoft::WRL::ClassicCom>,
          IDropTarget> {
 public:
  FileDropTarget(HWND window, moodiary::WindowEvents* events)
      : window_(window), events_(events) {}

  HRESULT STDMETHODCALLTYPE DragEnter(IDataObject* data, DWORD, POINTL point,
                                      DWORD* effect) override {
    paths_ = Files(data);
    return Send(&moodiary::WindowEvents::DragEntered, point, effect);
  }

  HRESULT STDMETHODCALLTYPE DragOver(DWORD, POINTL point, DWORD* effect) override {
    return Send(&moodiary::WindowEvents::DragUpdated, point, effect);
  }

  HRESULT STDMETHODCALLTYPE DragLeave() override {
    paths_.clear();
    events_->DragExited([] {}, [](const moodiary::FlutterError&) {});
    return S_OK;
  }

  HRESULT STDMETHODCALLTYPE Drop(IDataObject* data, DWORD, POINTL point,
                                 DWORD* effect) override {
    paths_ = Files(data);
    Send(&moodiary::WindowEvents::FilesDropped, point, effect);
    if (*effect == DROPEFFECT_NONE) return DragLeave();
    paths_.clear();
    return S_OK;
  }

 private:
  static flutter::EncodableList Files(IDataObject* data) {
    FORMATETC format{CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
    STGMEDIUM storage{};
    if (FAILED(data->GetData(&format, &storage))) return {};
    auto paths = ReadPaths(reinterpret_cast<HDROP>(storage.hGlobal));
    ReleaseStgMedium(&storage);
    return paths;
  }

  HRESULT Send(decltype(&moodiary::WindowEvents::DragEntered) method,
               POINTL point, DWORD* effect) {
    *effect &= paths_.empty() ? DROPEFFECT_NONE : DROPEFFECT_COPY;
    if (*effect == DROPEFFECT_NONE) return S_OK;
    POINT client{point.x, point.y};
    ScreenToClient(window_, &client);
    const UINT dpi = FlutterDesktopGetDpiForMonitor(
        MonitorFromWindow(window_, MONITOR_DEFAULTTONEAREST));
    const double scale = dpi > 0 ? dpi / 96.0 : 1.0;
    (events_->*method)(client.x / scale, client.y / scale, paths_, [] {},
                      [](const moodiary::FlutterError&) {});
    return S_OK;
  }

  HWND window_;
  moodiary::WindowEvents* events_;
  flutter::EncodableList paths_;
};

}  // namespace

moodiary::ErrorOr<int64_t> FlutterWindow::Handle() {
  return reinterpret_cast<int64_t>(GetHandle());
}

moodiary::ErrorOr<bool> FlutterWindow::PublishExport(
    const std::string& staged, const std::string& destination) {
  const auto from = std::filesystem::u8path(staged);
  const auto to = std::filesystem::u8path(destination);
  if (MoveFileExW(from.c_str(), to.c_str(), 0)) return true;
  const DWORD error = GetLastError();
  if (error == ERROR_FILE_EXISTS || error == ERROR_ALREADY_EXISTS) return false;
  return moodiary::FlutterError("export", std::to_string(error));
}

std::optional<moodiary::FlutterError> FlutterWindow::CommitExport(
    const std::string& staged, const std::string& destination) {
  // Same-volume move only. Never delete or copy over the destination first.
  if (!MoveFileExW(std::filesystem::u8path(staged).c_str(),
                   std::filesystem::u8path(destination).c_str(),
                   MOVEFILE_REPLACE_EXISTING)) {
    return moodiary::FlutterError("export", std::to_string(GetLastError()));
  }
  return std::nullopt;
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();
  const int width = frame.right - frame.left;
  const int height = frame.bottom - frame.top;

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      width, height, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  auto* engine = flutter_controller_->engine();
  RegisterPlugins(engine);
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  window_events_ = std::make_unique<moodiary::WindowEvents>(engine->messenger());
  moodiary::WindowHost::SetUp(engine->messenger(), this);
  moodiary::WindowsExportHost::SetUp(engine->messenger(), this);
  ole_initialized_ = SUCCEEDED(OleInitialize(nullptr));
  if (ole_initialized_) {
    auto target = Microsoft::WRL::Make<FileDropTarget>(
        GetHandle(), window_events_.get());
    drop_registered_ =
        target && SUCCEEDED(RegisterDragDrop(GetHandle(), target.Get()));
  }
  if (!drop_registered_) DragAcceptFiles(GetHandle(), TRUE);
  flutter_controller_->ForceRedraw();
  return true;
}

void FlutterWindow::OnDestroy() {
  if (window_events_) {
    if (drop_registered_) {
      RevokeDragDrop(GetHandle());
      drop_registered_ = false;
    }
    if (ole_initialized_) OleUninitialize();
    moodiary::WindowsExportHost::SetUp(flutter_controller_->engine()->messenger(), nullptr);
    moodiary::WindowHost::SetUp(flutter_controller_->engine()->messenger(), nullptr);
    window_events_.reset();
  }
  flutter_controller_.reset();
  Win32Window::OnDestroy();
}

void FlutterWindow::FlushForSessionEnd(HWND hwnd) {
  if (!window_events_ || session_flushing_ || session_flushed_) {
    return;
  }
  session_flushing_ = true;
  auto completed = std::make_shared<bool>(false);
  ShutdownBlockReasonCreate(hwnd, L"Saving pending diary edits...");

  window_events_->SessionEnding(
      [completed] { *completed = true; },
      [completed](const moodiary::FlutterError&) { *completed = true; });

  const ULONGLONG deadline = GetTickCount64() + kSessionFlushTimeoutMs;
  while (!*completed) {
    const ULONGLONG now = GetTickCount64();
    if (now >= deadline) break;
    const DWORD remaining = static_cast<DWORD>(deadline - now);
    MSG msg{};
    while (PeekMessage(&msg, nullptr, 0, 0, PM_REMOVE)) {
      if (msg.message == WM_QUIT) {
        PostQuitMessage(static_cast<int>(msg.wParam));
        *completed = true;
        break;
      }
      TranslateMessage(&msg);
      DispatchMessage(&msg);
    }
    if (!*completed) {
      MsgWaitForMultipleObjects(0, nullptr, FALSE, remaining > 50 ? 50 : remaining,
                                QS_ALLINPUT);
    }
  }

  ShutdownBlockReasonDestroy(hwnd);
  session_flushing_ = false;
  session_flushed_ = true;
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_DESTROY && drop_registered_) {
    RevokeDragDrop(hwnd);
    drop_registered_ = false;
  }
  if (message == WM_DROPFILES && window_events_) {
    HDROP drop = reinterpret_cast<HDROP>(wparam);
    POINT pt{};
    DragQueryPoint(drop, &pt);
    const HMONITOR monitor =
        MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
    const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
    const double scale = dpi > 0 ? static_cast<double>(dpi) / 96.0 : 1.0;

    const auto paths = ReadPaths(drop);
    DragFinish(drop);

    if (!paths.empty()) {
      window_events_->FilesDropped(
          static_cast<double>(pt.x) / scale,
          static_cast<double>(pt.y) / scale, paths, [] {},
          [](const moodiary::FlutterError&) {});
    }
    return 0;
  }
  if (message == WM_POWERBROADCAST && wparam == PBT_APMSUSPEND &&
      window_events_) {
    window_events_->Sleep([] {}, [](const moodiary::FlutterError&) {});
  } else if (message == WM_QUERYENDSESSION) {
    session_flushed_ = false;
    FlushForSessionEnd(hwnd);
    return TRUE;
  } else if (message == WM_ENDSESSION) {
    if (wparam == TRUE) {
      FlushForSessionEnd(hwnd);
    } else {
      session_flushed_ = false;
    }
    return 0;
  }

  if (flutter_controller_) {
    auto result = flutter_controller_->HandleTopLevelWindowProc(
        hwnd, message, wparam, lparam);
    if (result) return *result;
    if (message == WM_FONTCHANGE) {
      flutter_controller_->engine()->ReloadSystemFonts();
    }
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
