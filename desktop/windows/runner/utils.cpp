#include "utils.h"

#include <flutter_windows.h>
#include <io.h>
#include <stdio.h>
#include <windows.h>

#include <iostream>

void CreateAndAttachConsole() {
  if (::AllocConsole()) {
    FILE* unused;
    if (freopen_s(&unused, "CONOUT$", "w", stdout)) {
      _dup2(_fileno(stdout), 1);
    }
    if (freopen_s(&unused, "CONOUT$", "w", stderr)) {
      _dup2(_fileno(stdout), 2);
    }
    std::ios::sync_with_stdio();
    FlutterDesktopResyncOutputStreams();
  }
}

std::string Utf8FromUtf16(const wchar_t* utf16_string) {
  if (!utf16_string) return {};
  const int input_len =
      static_cast<int>(wcsnlen(utf16_string, UNICODE_STRING_MAX_CHARS));
  const int target_len = ::WideCharToMultiByte(
      CP_UTF8, WC_ERR_INVALID_CHARS, utf16_string, input_len, nullptr, 0,
      nullptr, nullptr);
  std::string utf8;
  if (target_len <= 0 || static_cast<size_t>(target_len) > utf8.max_size()) {
    return {};
  }
  utf8.resize(static_cast<size_t>(target_len));
  if (::WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, utf16_string,
                            input_len, utf8.data(), target_len, nullptr,
                            nullptr) == 0) {
    return {};
  }
  return utf8;
}
