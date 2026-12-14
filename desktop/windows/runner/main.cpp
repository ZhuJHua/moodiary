#include <flutter/dart_project.h>
#include <windows.h>
#include <VersionHelpers.h>
#include <sddl.h>

#include "flutter_window.h"
#include "utils.h"

namespace {

// The application support directory is shared by all sessions of this user.
HANDLE CreateUserMutex(bool& already_running) {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return nullptr;
  }
  alignas(TOKEN_USER) BYTE buffer[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
  DWORD size = 0;
  const BOOL ok = GetTokenInformation(token, TokenUser, buffer, sizeof(buffer),
                                      &size);
  CloseHandle(token);
  LPWSTR sid = nullptr;
  if (!ok || !ConvertSidToStringSidW(
                 reinterpret_cast<TOKEN_USER*>(buffer)->User.Sid, &sid)) {
    return nullptr;
  }
  const std::wstring name = std::wstring(L"Global\\cn.yooss.moodiary.") + sid;
  LocalFree(sid);
  HANDLE mutex = CreateMutexW(nullptr, TRUE, name.c_str());
  already_running = GetLastError() == ERROR_ALREADY_EXISTS;
  return mutex;
}

bool ActivateExistingWindow() {
  HWND window = FindWindowW(L"Moodiary", nullptr);
  if (!window) {
    return false;
  }
  DWORD process_id = 0;
  GetWindowThreadProcessId(window, &process_id);
  if (process_id) {
    AllowSetForegroundWindow(process_id);
  }
  if (!IsWindowVisible(window)) {
    // Let the first launch restore its geometry before showing the window.
    return false;
  }
  if (IsIconic(window)) {
    ShowWindowAsync(window, SW_RESTORE);
    return false;
  }
  HWND target = GetLastActivePopup(window);
  if (!IsWindowVisible(target)) {
    target = window;
  }
  return GetForegroundWindow() == target || SetForegroundWindow(target);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Windows 10, version 2004 (build 19041) or later.
  OSVERSIONINFOEXW minimum = {};
  minimum.dwOSVersionInfoSize = sizeof(minimum);
  minimum.dwBuildNumber = 19041;
  const auto condition =
      VerSetConditionMask(0, VER_BUILDNUMBER, VER_GREATER_EQUAL);
  if (!IsWindows10OrGreater() ||
      !VerifyVersionInfoW(&minimum, VER_BUILDNUMBER, condition)) {
    return EXIT_FAILURE;
  }

  // The primary process keeps the mutex handle open for its entire lifetime.
  bool already_running = false;
  HANDLE instance_mutex = CreateUserMutex(already_running);
  if (!instance_mutex) {
    return EXIT_FAILURE;
  }
  if (already_running) {
    // A handle keeps the named object alive. Wait for ownership as well as
    // checking the window so a dying primary can hand off to one launcher.
    for (int attempt = 0; ; ++attempt) {
      DWORD result = WaitForSingleObject(instance_mutex, attempt == 0 ? 0 : 50);
      if (result == WAIT_OBJECT_0 || result == WAIT_ABANDONED) {
        break;
      }
      if (result == WAIT_TIMEOUT && ActivateExistingWindow()) {
        CloseHandle(instance_mutex);
        return EXIT_SUCCESS;
      }
      if (result != WAIT_TIMEOUT || attempt >= 100) {
        CloseHandle(instance_mutex);
        MessageBoxW(nullptr,
                    L"Moodiary is already running for this user. Its window "
                    L"could not be activated. Check your other sign-in sessions.",
                    L"Moodiary", MB_OK | MB_ICONWARNING);
        return EXIT_FAILURE;
      }
    }
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1200, 800);
  if (!window.Create(L"Moodiary", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
