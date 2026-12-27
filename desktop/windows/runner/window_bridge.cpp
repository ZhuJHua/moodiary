#include "window_bridge.h"

#include <ole2.h>
#include <wtsapi32.h>

#include <cstring>

namespace {

// Matches GUID_CONSOLE_DISPLAY_STATE from <winnt.h>.
constexpr GUID kGuidConsoleDisplayState = {
    0x6fe69556,
    0x704a,
    0x47a0,
    {0x8f, 0x24, 0xc2, 0x8d, 0x93, 0x6f, 0xda, 0x47}};

constexpr DWORD kDisplayStateOff = 0;
constexpr ULONGLONG kSessionFlushTimeoutMs = 5000;

void NoopOk() {}
void NoopErr(const moodiary_desktop::FlutterError&) {}

}  // namespace

void WindowBridge::Attach(HWND window_hwnd,
                          HWND content_hwnd,
                          flutter::BinaryMessenger* messenger) {
  window_hwnd_ = window_hwnd;
  messenger_ = messenger;
  events_ = std::make_unique<moodiary_desktop::WindowEvents>(messenger);
  moodiary_desktop::WindowHost::SetUp(messenger, this);

  power_notify_handle_ = ::RegisterPowerSettingNotification(
      window_hwnd, &kGuidConsoleDisplayState, DEVICE_NOTIFY_WINDOW_HANDLE);
  ::WTSRegisterSessionNotification(window_hwnd, NOTIFY_FOR_THIS_SESSION);

  Microsoft::WRL::ComPtr<FileDropTarget> drop_target;
  drop_target.Attach(new FileDropTarget(
      window_hwnd, content_hwnd,
      [this](FileDropPhase phase, double x, double y,
             const std::vector<std::string>& paths) {
        OnFileDrag(phase, x, y, paths);
      }));
  // OLE walks up from child windows (the Flutter view) to the top-level HWND.
  ::RegisterDragDrop(window_hwnd, drop_target.Get());
}

void WindowBridge::Detach() {
  if (!events_) return;
  moodiary_desktop::WindowHost::SetUp(messenger_, nullptr);
  events_.reset();
  dart_events_ready_ = false;
  ::RevokeDragDrop(window_hwnd_);
  ::UnregisterPowerSettingNotification(power_notify_handle_);
  ::WTSUnRegisterSessionNotification(window_hwnd_);
}

std::optional<LRESULT> WindowBridge::HandleMessage(HWND hwnd,
                                                   UINT message,
                                                   WPARAM wparam,
                                                   LPARAM lparam) {
  switch (message) {
    case WM_POWERBROADCAST:
      if (wparam == PBT_APMSUSPEND) {
        NotifySleep();
      } else if (wparam == PBT_POWERSETTINGCHANGE) {
        const auto* setting =
            reinterpret_cast<const POWERBROADCAST_SETTING*>(lparam);
        if (::IsEqualGUID(setting->PowerSetting, kGuidConsoleDisplayState)) {
          DWORD state = 1;
          std::memcpy(&state, setting->Data, sizeof(DWORD));
          if (state == kDisplayStateOff) NotifySleep();
        }
      }
      return std::nullopt;

    case WM_WTSSESSION_CHANGE:
      if (wparam == WTS_SESSION_LOCK) NotifySleep();
      return std::nullopt;

    case WM_QUERYENDSESSION:
      return TRUE;

    case WM_ENDSESSION:
      // Another app may still cancel; only a confirmed end shuts services down.
      if (wparam != FALSE) FlushForSessionEnd(hwnd);
      return 0;
  }
  return std::nullopt;
}

moodiary_desktop::ErrorOr<int64_t> WindowBridge::Handle() {
  // DesktopWindow.configure registers WindowEvents right before handle().
  dart_events_ready_ = true;
  return reinterpret_cast<int64_t>(window_hwnd_);
}

std::optional<moodiary_desktop::FlutterError> WindowBridge::ExitAnswered() {
  return std::nullopt;
}

void WindowBridge::NotifySleep() {
  if (dart_events_ready_) events_->Sleep(NoopOk, NoopErr);
}

void WindowBridge::FlushForSessionEnd(HWND hwnd) {
  if (!dart_events_ready_) return;

  const auto completed = std::make_shared<bool>(false);
  ::ShutdownBlockReasonCreate(hwnd, L"Saving Moodiary data...");
  events_->SessionEnding(
      [completed]() { *completed = true; },
      [completed](const moodiary_desktop::FlutterError&) { *completed = true; });

  // The reply arrives through this thread's message queue.
  const ULONGLONG deadline = ::GetTickCount64() + kSessionFlushTimeoutMs;
  for (;;) {
    const ULONGLONG now = ::GetTickCount64();
    if (*completed || !events_ || now >= deadline) break;
    MSG msg{};
    if (::PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) {
      ::TranslateMessage(&msg);
      ::DispatchMessageW(&msg);
    } else {
      ::MsgWaitForMultipleObjects(0, nullptr, FALSE,
                                  static_cast<DWORD>(deadline - now),
                                  QS_ALLINPUT);
    }
  }
  ::ShutdownBlockReasonDestroy(hwnd);
}

void WindowBridge::OnFileDrag(FileDropPhase phase,
                              double x,
                              double y,
                              const std::vector<std::string>& paths) {
  if (!dart_events_ready_) return;
  const flutter::EncodableList list(paths.begin(), paths.end());
  switch (phase) {
    case FileDropPhase::kEnter:
      events_->DragEntered(x, y, list, NoopOk, NoopErr);
      break;
    case FileDropPhase::kUpdate:
      events_->DragUpdated(x, y, list, NoopOk, NoopErr);
      break;
    case FileDropPhase::kExit:
      events_->DragExited(NoopOk, NoopErr);
      break;
    case FileDropPhase::kDrop:
      events_->FilesDropped(x, y, list, NoopOk, NoopErr);
      break;
  }
}
