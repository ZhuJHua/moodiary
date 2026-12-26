#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <ole2.h>

#include <utility>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kSingleInstanceMutexName[] =
    L"Local\\cn.yooss.moodiary.desktop";

struct ScopedOleInit {
  bool ok = SUCCEEDED(::OleInitialize(nullptr));
  ~ScopedOleInit() {
    if (ok) ::OleUninitialize();
  }
};

struct ScopedHandle {
  HANDLE handle = nullptr;
  ~ScopedHandle() {
    if (handle) ::CloseHandle(handle);
  }
};

void RevealExistingInstance() {
  HWND existing = ::FindWindowW(Win32Window::WindowClassName(), nullptr);
  if (!existing) return;
  DWORD pid = 0;
  ::GetWindowThreadProcessId(existing, &pid);
  if (pid != 0) ::AllowSetForegroundWindow(pid);
  if (const UINT msg = ::RegisterWindowMessageW(kMoodiaryRevealWindowMessage)) {
    ::PostMessageW(existing, msg, 0, 0);
  }
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance,
                      _In_opt_ HINSTANCE prev,
                      _In_ wchar_t* command_line,
                      _In_ int show_command) {
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // OLE STA is required for RegisterDragDrop and platform plugins.
  ScopedOleInit ole_init;

  HANDLE raw_mutex = ::CreateMutexW(nullptr, FALSE, kSingleInstanceMutexName);
  const DWORD mutex_error = ::GetLastError();
  ScopedHandle single_instance_mutex{raw_mutex};
  if ((raw_mutex == nullptr && mutex_error == ERROR_ACCESS_DENIED) ||
      (raw_mutex != nullptr && mutex_error == ERROR_ALREADY_EXISTS)) {
    RevealExistingInstance();
    return EXIT_SUCCESS;
  }

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(GetCommandLineArguments());

  FlutterWindow window(project);
  if (!window.Create(L"Moodiary", Win32Window::Point(10, 10),
                     Win32Window::Size(1200, 800))) {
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
