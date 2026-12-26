#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <ole2.h>

#include <string>
#include <utility>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr const wchar_t kSingleInstanceMutexName[] =
    L"Local\\cn.yooss.moodiary.desktop";

class ScopedOleInit {
 public:
  ScopedOleInit() : initialized_(SUCCEEDED(::OleInitialize(nullptr))) {}
  ~ScopedOleInit() {
    if (initialized_) {
      ::OleUninitialize();
    }
  }
  ScopedOleInit(const ScopedOleInit&) = delete;
  ScopedOleInit& operator=(const ScopedOleInit&) = delete;

 private:
  bool initialized_ = false;
};

class ScopedHandle {
 public:
  explicit ScopedHandle(HANDLE handle) : handle_(handle) {}
  ~ScopedHandle() {
    if (handle_) {
      ::CloseHandle(handle_);
    }
  }
  ScopedHandle(const ScopedHandle&) = delete;
  ScopedHandle& operator=(const ScopedHandle&) = delete;

 private:
  HANDLE handle_ = nullptr;
};

void RevealExistingInstance() {
  HWND existing = ::FindWindowW(Win32Window::WindowClassName(), nullptr);
  if (!existing) {
    return;
  }
  DWORD pid = 0;
  ::GetWindowThreadProcessId(existing, &pid);
  if (pid != 0) {
    ::AllowSetForegroundWindow(pid);
  }
  const UINT reveal_msg =
      ::RegisterWindowMessageW(kMoodiaryRevealWindowMessage);
  if (reveal_msg != 0) {
    ::PostMessageW(existing, reveal_msg, 0, 0);
  }
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance,
                      _In_opt_ HINSTANCE prev,
                      _In_ wchar_t* command_line,
                      _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize OLE/COM STA for RegisterDragDrop and platform plugins.
  ScopedOleInit ole_init;

  // Enforce a single Moodiary desktop instance per user session.
  HANDLE raw_mutex =
      ::CreateMutexW(nullptr, FALSE, kSingleInstanceMutexName);
  const DWORD mutex_error = ::GetLastError();
  ScopedHandle single_instance_mutex(raw_mutex);
  if ((raw_mutex == nullptr && mutex_error == ERROR_ACCESS_DENIED) ||
      (raw_mutex != nullptr && mutex_error == ERROR_ALREADY_EXISTS)) {
    RevealExistingInstance();
    return EXIT_SUCCESS;
  }

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments = GetCommandLineArguments();
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1200, 800);
  if (!window.Create(L"Moodiary", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg{};
  while (::GetMessageW(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessageW(&msg);
  }

  return EXIT_SUCCESS;
}
