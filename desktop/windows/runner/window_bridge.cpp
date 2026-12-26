#include "window_bridge.h"

#include <ole2.h>
#include <shellscalingapi.h>
#include <wtsapi32.h>

#include <algorithm>
#include <cstring>
#include <utility>
#include <vector>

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

double SafeScale(double scale) {
  return scale > 0.0 ? scale : 1.0;
}

double GetMonitorScale(HMONITOR monitor) {
  UINT x = 96, y = 96;
  return (monitor &&
          SUCCEEDED(::GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &x, &y)) &&
          x > 0)
             ? static_cast<double>(x) / 96.0
             : 1.0;
}

struct LayoutMonitor {
  RECT physical{};
  RECT work{};
  double scale = 1.0;
  bool primary = false;
  double logical_x = 0.0;
  double logical_y = 0.0;
  double logical_width = 0.0;
  double logical_height = 0.0;
};

// Mirrors nativeapi's screen_layout::PlaceAgainst so workAreas() matches
// Window.bounds logical coordinates across multi-DPI monitors.
bool PlaceAgainst(const LayoutMonitor& parent, LayoutMonitor& child) {
  const RECT& p = parent.physical;
  const RECT& c = child.physical;
  const double ps = SafeScale(parent.scale);
  const double cs = SafeScale(child.scale);
  const double child_w = static_cast<double>(c.right - c.left) / cs;
  const double child_h = static_cast<double>(c.bottom - c.top) / cs;
  const bool rows_overlap = c.top < p.bottom && c.bottom > p.top;
  const bool cols_overlap = c.left < p.right && c.right > p.left;

  if (rows_overlap && c.left == p.right) {
    child.logical_x = parent.logical_x + parent.logical_width;
    child.logical_y = parent.logical_y + static_cast<double>(c.top - p.top) / ps;
  } else if (rows_overlap && c.right == p.left) {
    child.logical_x = parent.logical_x - child_w;
    child.logical_y = parent.logical_y + static_cast<double>(c.top - p.top) / ps;
  } else if (cols_overlap && c.top == p.bottom) {
    child.logical_x = parent.logical_x + static_cast<double>(c.left - p.left) / ps;
    child.logical_y = parent.logical_y + parent.logical_height;
  } else if (cols_overlap && c.bottom == p.top) {
    child.logical_x = parent.logical_x + static_cast<double>(c.left - p.left) / ps;
    child.logical_y = parent.logical_y - child_h;
  } else {
    return false;
  }
  child.logical_width = child_w;
  child.logical_height = child_h;
  return true;
}

void ArrangeMonitors(std::vector<LayoutMonitor>& monitors) {
  std::vector<bool> placed(monitors.size(), false);
  auto place_alone = [&](size_t idx) {
    LayoutMonitor& m = monitors[idx];
    const double s = SafeScale(m.scale);
    m.logical_x = static_cast<double>(m.physical.left) / s;
    m.logical_y = static_cast<double>(m.physical.top) / s;
    m.logical_width = static_cast<double>(m.physical.right - m.physical.left) / s;
    m.logical_height = static_cast<double>(m.physical.bottom - m.physical.top) / s;
    placed[idx] = true;
  };

  for (size_t i = 0; i < monitors.size(); ++i) {
    if (monitors[i].primary) {
      place_alone(i);
      break;
    }
  }

  for (;;) {
    bool progress = false;
    for (size_t i = 0; i < monitors.size(); ++i) {
      if (placed[i]) continue;
      for (size_t j = 0; j < monitors.size() && !placed[i]; ++j) {
        if (placed[j] && PlaceAgainst(monitors[j], monitors[i])) {
          placed[i] = true;
          progress = true;
        }
      }
    }
    if (progress) continue;
    auto it = std::find(placed.begin(), placed.end(), false);
    if (it == placed.end()) break;
    place_alone(static_cast<size_t>(it - placed.begin()));
  }
}

moodiary_desktop::WindowWorkArea ToWorkArea(const LayoutMonitor& m) {
  const double s = SafeScale(m.scale);
  return moodiary_desktop::WindowWorkArea(
      m.logical_x + static_cast<double>(m.work.left - m.physical.left) / s,
      m.logical_y + static_cast<double>(m.work.top - m.physical.top) / s,
      static_cast<double>(m.work.right - m.work.left) / s,
      static_cast<double>(m.work.bottom - m.work.top) / s);
}

}  // namespace

void WindowBridge::Attach(HWND window_hwnd,
                          HWND content_hwnd,
                          flutter::BinaryMessenger* messenger,
                          std::function<void(bool)> on_set_appearance) {
  Detach();
  window_hwnd_ = window_hwnd;
  content_hwnd_ = content_hwnd;
  messenger_ = messenger;
  on_set_appearance_ = std::move(on_set_appearance);
  alive_ = std::make_shared<bool>(true);

  if (messenger_) {
    events_ = std::make_unique<moodiary_desktop::WindowEvents>(messenger_);
    moodiary_desktop::WindowHost::SetUp(messenger_, this);
  }
  if (!window_hwnd_ || !::IsWindow(window_hwnd_)) return;

  power_notify_handle_ = ::RegisterPowerSettingNotification(
      window_hwnd_, &kGuidConsoleDisplayState, DEVICE_NOTIFY_WINDOW_HANDLE);
  wts_registered_ =
      ::WTSRegisterSessionNotification(window_hwnd_, NOTIFY_FOR_THIS_SESSION) !=
      FALSE;

  FileDropCallbacks callbacks;
  callbacks.on_enter = [this](double x, double y,
                              const std::vector<std::string>& paths) {
    if (events_ && dart_events_ready_) {
      events_->DragEntered(x, y, ToEncodablePaths(paths), NoopOk, NoopErr);
    }
  };
  callbacks.on_update = [this](double x, double y,
                               const std::vector<std::string>& paths) {
    if (events_ && dart_events_ready_) {
      events_->DragUpdated(x, y, ToEncodablePaths(paths), NoopOk, NoopErr);
    }
  };
  callbacks.on_exit = [this]() {
    if (events_ && dart_events_ready_) events_->DragExited(NoopOk, NoopErr);
  };
  callbacks.on_drop = [this](double x, double y,
                             const std::vector<std::string>& paths) {
    if (events_ && dart_events_ready_) {
      events_->FilesDropped(x, y, ToEncodablePaths(paths), NoopOk, NoopErr);
    }
  };

  drop_target_ =
      new FileDropTarget(window_hwnd_, content_hwnd_, std::move(callbacks));
  // OLE walks up from child windows (the Flutter view) to the top-level HWND.
  HRESULT hr = ::RegisterDragDrop(window_hwnd_, drop_target_);
  if (hr == DRAGDROP_E_ALREADYREGISTERED) {
    ::RevokeDragDrop(window_hwnd_);
    hr = ::RegisterDragDrop(window_hwnd_, drop_target_);
  }
  if (SUCCEEDED(hr)) {
    drop_registered_ = true;
  } else {
    drop_target_->Detach();
    drop_target_->Release();
    drop_target_ = nullptr;
  }
}

void WindowBridge::Detach() {
  if (alive_) *alive_ = false;
  if (drop_target_) drop_target_->Detach();
  if (drop_registered_ && window_hwnd_ && ::IsWindow(window_hwnd_)) {
    ::RevokeDragDrop(window_hwnd_);
  }
  drop_registered_ = false;
  if (drop_target_) {
    drop_target_->Release();
    drop_target_ = nullptr;
  }
  if (power_notify_handle_) {
    ::UnregisterPowerSettingNotification(power_notify_handle_);
    power_notify_handle_ = nullptr;
  }
  if (wts_registered_ && window_hwnd_ && ::IsWindow(window_hwnd_)) {
    ::WTSUnRegisterSessionNotification(window_hwnd_);
  }
  wts_registered_ = false;
  if (messenger_) {
    moodiary_desktop::WindowHost::SetUp(messenger_, nullptr);
    messenger_ = nullptr;
  }
  events_.reset();
  on_set_appearance_ = nullptr;
  window_hwnd_ = nullptr;
  content_hwnd_ = nullptr;
  dart_events_ready_ = false;
  session_flush_in_progress_ = false;
  session_flush_done_ = false;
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
        if (setting &&
            ::IsEqualGUID(setting->PowerSetting, kGuidConsoleDisplayState) &&
            setting->DataLength >= sizeof(DWORD)) {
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
      if (!session_flush_in_progress_ && !session_flush_done_) {
        FlushForSessionEnd(hwnd);
      }
      return TRUE;

    case WM_ENDSESSION:
      if (wparam == FALSE) {
        session_flush_done_ = false;
      } else if (!session_flush_in_progress_ && !session_flush_done_) {
        FlushForSessionEnd(hwnd);
      }
      return 0;

    case WM_DESTROY:
      Detach();
      return std::nullopt;
  }
  return std::nullopt;
}

moodiary_desktop::ErrorOr<int64_t> WindowBridge::Handle() {
  if (!window_hwnd_ || !::IsWindow(window_hwnd_)) {
    return moodiary_desktop::FlutterError("invalid_window",
                                          "Host window handle is unavailable.");
  }
  // DesktopWindow.configure registers WindowEvents right before handle().
  dart_events_ready_ = true;
  return reinterpret_cast<int64_t>(window_hwnd_);
}

moodiary_desktop::ErrorOr<flutter::EncodableList> WindowBridge::WorkAreas() {
  std::vector<LayoutMonitor> monitors;
  ::EnumDisplayMonitors(
      nullptr, nullptr,
      [](HMONITOR monitor, HDC, LPRECT, LPARAM data) -> BOOL {
        MONITORINFO info{sizeof(info)};
        if (::GetMonitorInfoW(monitor, &info)) {
          reinterpret_cast<std::vector<LayoutMonitor>*>(data)->push_back(
              {info.rcMonitor, info.rcWork, GetMonitorScale(monitor),
               (info.dwFlags & MONITORINFOF_PRIMARY) != 0});
        }
        return TRUE;
      },
      reinterpret_cast<LPARAM>(&monitors));

  ArrangeMonitors(monitors);

  // Emit primary monitor first to match macOS NSScreen.screens.first.
  flutter::EncodableList result;
  result.reserve(monitors.size());
  for (bool want_primary : {true, false}) {
    for (const auto& m : monitors) {
      if (m.primary == want_primary) {
        result.push_back(flutter::CustomEncodableValue(ToWorkArea(m)));
      }
    }
  }
  return result;
}

std::optional<moodiary_desktop::FlutterError> WindowBridge::SetAppearance(
    bool dark) {
  if (on_set_appearance_) on_set_appearance_(dark);
  return std::nullopt;
}

std::optional<moodiary_desktop::FlutterError> WindowBridge::ExitAnswered() {
  return std::nullopt;
}

void WindowBridge::NotifySleep() {
  if (events_ && dart_events_ready_) events_->Sleep(NoopOk, NoopErr);
}

void WindowBridge::FlushForSessionEnd(HWND hwnd) {
  if (!events_ || !dart_events_ready_ || !hwnd || !::IsWindow(hwnd)) {
    session_flush_done_ = true;
    return;
  }

  session_flush_in_progress_ = true;
  auto alive = alive_;
  auto completed = std::make_shared<bool>(false);
  const BOOL block_created =
      ::ShutdownBlockReasonCreate(hwnd, L"Saving Moodiary data...");

  events_->SessionEnding(
      [completed]() { *completed = true; },
      [completed](const moodiary_desktop::FlutterError&) { *completed = true; });

  const ULONGLONG deadline = ::GetTickCount64() + kSessionFlushTimeoutMs;
  bool quit_seen = false;
  WPARAM quit_code = 0;

  while (*alive && !*completed && ::IsWindow(hwnd)) {
    const ULONGLONG now = ::GetTickCount64();
    if (now >= deadline) break;

    MSG msg{};
    bool pumped = false;
    while (::PeekMessageW(&msg, nullptr, 0, 0, PM_REMOVE)) {
      pumped = true;
      if (msg.message == WM_QUIT) {
        quit_seen = true;
        quit_code = msg.wParam;
        break;
      }
      ::TranslateMessage(&msg);
      ::DispatchMessageW(&msg);
      if (!*alive || *completed || !::IsWindow(hwnd)) break;
    }
    if (quit_seen || !*alive || *completed || !::IsWindow(hwnd)) break;
    if (!pumped) {
      const DWORD wait = ::MsgWaitForMultipleObjects(
          0, nullptr, FALSE, static_cast<DWORD>(deadline - now), QS_ALLINPUT);
      if (wait == WAIT_TIMEOUT || wait == WAIT_FAILED) break;
    }
  }

  if (quit_seen) ::PostQuitMessage(static_cast<int>(quit_code));
  if (block_created && ::IsWindow(hwnd)) ::ShutdownBlockReasonDestroy(hwnd);
  if (*alive) {
    session_flush_in_progress_ = false;
    session_flush_done_ = true;
  }
}

flutter::EncodableList WindowBridge::ToEncodablePaths(
    const std::vector<std::string>& paths) {
  flutter::EncodableList list;
  list.reserve(paths.size());
  for (const auto& path : paths) {
    list.push_back(flutter::EncodableValue(path));
  }
  return list;
}
