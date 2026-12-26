#include "window_bridge.h"

#include <ole2.h>
#include <shellscalingapi.h>
#include <wtsapi32.h>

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

double SafeScale(double scale) {
  return scale > 0.0 ? scale : 1.0;
}

double GetMonitorScaleFactor(HMONITOR monitor) {
  if (!monitor) {
    return 1.0;
  }
  UINT dpi_x = 96;
  UINT dpi_y = 96;
  if (SUCCEEDED(
          ::GetDpiForMonitor(monitor, MDT_EFFECTIVE_DPI, &dpi_x, &dpi_y)) &&
      dpi_x > 0) {
    return static_cast<double>(dpi_x) / 96.0;
  }
  return 1.0;
}

struct LayoutMonitor {
  RECT physical;
  RECT work;
  double scale;
  bool primary;
  double logical_x;
  double logical_y;
  double logical_width;
  double logical_height;
};

// Mirrors nativeapi's screen_layout::PlaceAgainst so workAreas() matches
// Window.bounds logical coordinates across multi-DPI monitors.
bool PlaceAgainst(const LayoutMonitor& parent, LayoutMonitor& child) {
  const RECT& p = parent.physical;
  const RECT& c = child.physical;
  const double ps = SafeScale(parent.scale);
  const double cs = SafeScale(child.scale);
  const double child_width = static_cast<double>(c.right - c.left) / cs;
  const double child_height = static_cast<double>(c.bottom - c.top) / cs;
  const bool rows_overlap = c.top < p.bottom && c.bottom > p.top;
  const bool columns_overlap = c.left < p.right && c.right > p.left;
  double x = 0.0;
  double y = 0.0;
  if (rows_overlap && c.left == p.right) {
    x = parent.logical_x + parent.logical_width;
    y = parent.logical_y + static_cast<double>(c.top - p.top) / ps;
  } else if (rows_overlap && c.right == p.left) {
    x = parent.logical_x - child_width;
    y = parent.logical_y + static_cast<double>(c.top - p.top) / ps;
  } else if (columns_overlap && c.top == p.bottom) {
    x = parent.logical_x + static_cast<double>(c.left - p.left) / ps;
    y = parent.logical_y + parent.logical_height;
  } else if (columns_overlap && c.bottom == p.top) {
    x = parent.logical_x + static_cast<double>(c.left - p.left) / ps;
    y = parent.logical_y - child_height;
  } else {
    return false;
  }
  child.logical_x = x;
  child.logical_y = y;
  child.logical_width = child_width;
  child.logical_height = child_height;
  return true;
}

void ArrangeMonitors(std::vector<LayoutMonitor>& monitors) {
  std::vector<bool> placed(monitors.size(), false);
  auto place_alone = [&](size_t index) {
    LayoutMonitor& m = monitors[index];
    const double s = SafeScale(m.scale);
    m.logical_x = static_cast<double>(m.physical.left) / s;
    m.logical_y = static_cast<double>(m.physical.top) / s;
    m.logical_width = static_cast<double>(m.physical.right - m.physical.left) / s;
    m.logical_height =
        static_cast<double>(m.physical.bottom - m.physical.top) / s;
    placed[index] = true;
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
      if (placed[i]) {
        continue;
      }
      for (size_t j = 0; j < monitors.size() && !placed[i]; ++j) {
        if (placed[j] && PlaceAgainst(monitors[j], monitors[i])) {
          placed[i] = true;
          progress = true;
        }
      }
    }
    if (progress) {
      continue;
    }
    size_t next = monitors.size();
    for (size_t i = 0; i < monitors.size(); ++i) {
      if (!placed[i]) {
        next = i;
        break;
      }
    }
    if (next == monitors.size()) {
      break;
    }
    place_alone(next);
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

WindowBridge::WindowBridge() = default;

WindowBridge::~WindowBridge() {
  Detach();
}

void WindowBridge::Attach(HWND window_hwnd,
                          HWND content_hwnd,
                          flutter::BinaryMessenger* messenger,
                          std::function<void(bool)> on_set_appearance) {
  Detach();
  window_hwnd_ = window_hwnd;
  content_hwnd_ = content_hwnd;
  messenger_ = messenger;
  on_set_appearance_ = std::move(on_set_appearance);
  lifetime_ = std::make_shared<LifetimeState>();
  dart_events_ready_ = false;
  exit_pending_ = false;
  session_flush_in_progress_ = false;
  session_flush_done_ = false;

  if (messenger_) {
    events_ = std::make_unique<moodiary_desktop::WindowEvents>(messenger_);
    moodiary_desktop::WindowHost::SetUp(messenger_, this);
  }

  if (window_hwnd_ && ::IsWindow(window_hwnd_)) {
    power_notify_handle_ = ::RegisterPowerSettingNotification(
        window_hwnd_, &kGuidConsoleDisplayState, DEVICE_NOTIFY_WINDOW_HANDLE);
    wts_registered_ =
        ::WTSRegisterSessionNotification(window_hwnd_, NOTIFY_FOR_THIS_SESSION) !=
        FALSE;

    FileDropCallbacks callbacks;
    callbacks.on_enter = [this](double x, double y,
                                const std::vector<std::string>& paths) {
      if (!events_ || !dart_events_ready_) {
        return;
      }
      events_->DragEntered(x, y, ToEncodablePaths(paths), []() {},
                           [](const moodiary_desktop::FlutterError&) {});
    };
    callbacks.on_update = [this](double x, double y,
                                 const std::vector<std::string>& paths) {
      if (!events_ || !dart_events_ready_) {
        return;
      }
      events_->DragUpdated(x, y, ToEncodablePaths(paths), []() {},
                           [](const moodiary_desktop::FlutterError&) {});
    };
    callbacks.on_exit = [this]() {
      if (!events_ || !dart_events_ready_) {
        return;
      }
      events_->DragExited([]() {},
                          [](const moodiary_desktop::FlutterError&) {});
    };
    callbacks.on_drop = [this](double x, double y,
                               const std::vector<std::string>& paths) {
      if (!events_ || !dart_events_ready_) {
        return;
      }
      events_->FilesDropped(x, y, ToEncodablePaths(paths), []() {},
                            [](const moodiary_desktop::FlutterError&) {});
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
}

void WindowBridge::Detach() {
  if (lifetime_) {
    lifetime_->alive = false;
  }

  if (drop_target_) {
    drop_target_->Detach();
  }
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
  exit_pending_ = false;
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
        if (setting != nullptr &&
            ::IsEqualGUID(setting->PowerSetting, kGuidConsoleDisplayState) &&
            setting->DataLength >= sizeof(DWORD)) {
          DWORD display_state = 1;
          std::memcpy(&display_state, setting->Data, sizeof(DWORD));
          if (display_state == kDisplayStateOff) {
            NotifySleep();
          }
        }
      }
      return std::nullopt;

    case WM_WTSSESSION_CHANGE:
      if (wparam == WTS_SESSION_LOCK) {
        NotifySleep();
      }
      return std::nullopt;

    case WM_QUERYENDSESSION:
      if (!session_flush_in_progress_ && !session_flush_done_) {
        FlushForSessionEnd(hwnd);
      }
      return TRUE;

    case WM_ENDSESSION:
      if (wparam == FALSE) {
        session_flush_done_ = false;
        exit_pending_ = false;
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
    return moodiary_desktop::FlutterError(
        "invalid_window", "Host window handle is unavailable.");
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
        auto* list = reinterpret_cast<std::vector<LayoutMonitor>*>(data);
        MONITORINFO info{};
        info.cbSize = sizeof(info);
        if (!::GetMonitorInfoW(monitor, &info)) {
          return TRUE;
        }
        list->push_back({
            info.rcMonitor,
            info.rcWork,
            GetMonitorScaleFactor(monitor),
            (info.dwFlags & MONITORINFOF_PRIMARY) != 0,
            0.0,
            0.0,
            0.0,
            0.0,
        });
        return TRUE;
      },
      reinterpret_cast<LPARAM>(&monitors));

  ArrangeMonitors(monitors);

  flutter::EncodableList result;
  result.reserve(monitors.size());
  // Emit primary monitor first so fitWindowBounds centers first-launch windows
  // on the primary display, matching macOS NSScreen.screens.first.
  for (const auto& m : monitors) {
    if (m.primary) {
      result.push_back(flutter::CustomEncodableValue(ToWorkArea(m)));
    }
  }
  for (const auto& m : monitors) {
    if (!m.primary) {
      result.push_back(flutter::CustomEncodableValue(ToWorkArea(m)));
    }
  }
  return result;
}

std::optional<moodiary_desktop::FlutterError> WindowBridge::SetAppearance(
    bool dark) {
  if (on_set_appearance_) {
    on_set_appearance_(dark);
  }
  return std::nullopt;
}

std::optional<moodiary_desktop::FlutterError> WindowBridge::ExitAnswered() {
  exit_pending_ = false;
  return std::nullopt;
}

void WindowBridge::NotifySleep() {
  if (!events_ || !dart_events_ready_) {
    return;
  }
  events_->Sleep([]() {}, [](const moodiary_desktop::FlutterError&) {});
}

void WindowBridge::FlushForSessionEnd(HWND hwnd) {
  if (!events_ || !dart_events_ready_ || !hwnd || !::IsWindow(hwnd)) {
    session_flush_done_ = true;
    return;
  }

  session_flush_in_progress_ = true;
  exit_pending_ = true;

  auto lifetime = lifetime_;
  auto completed = std::make_shared<bool>(false);
  const BOOL block_created =
      ::ShutdownBlockReasonCreate(hwnd, L"Saving Moodiary data...");

  events_->SessionEnding(
      [completed]() { *completed = true; },
      [completed](const moodiary_desktop::FlutterError&) {
        *completed = true;
      });

  const ULONGLONG deadline = ::GetTickCount64() + kSessionFlushTimeoutMs;
  bool quit_seen = false;
  WPARAM quit_code = 0;

  while (lifetime->alive && !*completed && ::IsWindow(hwnd)) {
    const ULONGLONG now = ::GetTickCount64();
    if (now >= deadline) {
      break;
    }
    const DWORD remaining = static_cast<DWORD>(deadline - now);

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
      if (!lifetime->alive || *completed || !::IsWindow(hwnd)) {
        break;
      }
    }
    if (quit_seen || !lifetime->alive || *completed || !::IsWindow(hwnd)) {
      break;
    }
    if (!pumped) {
      const DWORD wait_result =
          ::MsgWaitForMultipleObjects(0, nullptr, FALSE, remaining, QS_ALLINPUT);
      if (wait_result == WAIT_TIMEOUT || wait_result == WAIT_FAILED) {
        break;
      }
    }
  }

  if (quit_seen) {
    ::PostQuitMessage(static_cast<int>(quit_code));
  }
  if (block_created && ::IsWindow(hwnd)) {
    ::ShutdownBlockReasonDestroy(hwnd);
  }
  if (lifetime->alive) {
    session_flush_in_progress_ = false;
    session_flush_done_ = true;
  }
}

// static
flutter::EncodableList WindowBridge::ToEncodablePaths(
    const std::vector<std::string>& paths) {
  flutter::EncodableList list;
  list.reserve(paths.size());
  for (const auto& path : paths) {
    list.push_back(flutter::EncodableValue(path));
  }
  return list;
}
