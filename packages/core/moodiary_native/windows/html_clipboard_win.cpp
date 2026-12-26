#include "html_clipboard_win.h"

#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cwchar>
#include <optional>
#include <string>
#include <string_view>

#include "win_utils.h"

namespace moodiary_native {

namespace {

using html_clipboard::ErrorOr;
using html_clipboard::FlutterError;
using html_clipboard::HtmlClipboardContent;

UINT GetHtmlClipboardFormat() {
  static const UINT format = RegisterClipboardFormatW(L"HTML Format");
  return format;
}

bool StartsWithCaseInsensitive(std::string_view text, std::string_view prefix) {
  if (text.size() < prefix.size()) {
    return false;
  }
  for (size_t i = 0; i < prefix.size(); ++i) {
    if (std::tolower(static_cast<unsigned char>(text[i])) !=
        std::tolower(static_cast<unsigned char>(prefix[i]))) {
      return false;
    }
  }
  return true;
}

std::optional<int64_t> ParseHeaderOffset(std::string_view header,
                                         std::string_view key) {
  size_t pos = 0;
  while (pos < header.size()) {
    size_t line_end = header.find('\n', pos);
    if (line_end == std::string_view::npos) {
      line_end = header.size();
    }
    std::string_view line = header.substr(pos, line_end - pos);
    if (!line.empty() && line.back() == '\r') {
      line.remove_suffix(1);
    }
    if (StartsWithCaseInsensitive(line, key)) {
      std::string_view value = line.substr(key.size());
      while (!value.empty() &&
             (value.front() == ' ' || value.front() == '\t')) {
        value.remove_prefix(1);
      }
      if (!value.empty()) {
        std::string tmp(value);
        char* end_ptr = nullptr;
        long long parsed = std::strtoll(tmp.c_str(), &end_ptr, 10);
        if (end_ptr != tmp.c_str()) {
          return static_cast<int64_t>(parsed);
        }
      }
    }
    pos = line_end < header.size() ? line_end + 1 : header.size();
  }
  return std::nullopt;
}

std::string ExtractCfHtmlFragment(std::string_view raw) {
  // CF_HTML headers precede the first '<' tag.
  size_t header_end = raw.find('<');
  std::string_view header =
      header_end == std::string_view::npos ? raw : raw.substr(0, header_end);

  auto start_frag = ParseHeaderOffset(header, "StartFragment:");
  auto end_frag = ParseHeaderOffset(header, "EndFragment:");
  if (start_frag && end_frag && *start_frag >= 0 && *end_frag >= *start_frag &&
      static_cast<size_t>(*end_frag) <= raw.size()) {
    const size_t start = static_cast<size_t>(*start_frag);
    const size_t end = static_cast<size_t>(*end_frag);
    return std::string(raw.substr(start, end - start));
  }

  constexpr std::string_view kStartMarker = "<!--StartFragment-->";
  constexpr std::string_view kEndMarker = "<!--EndFragment-->";
  size_t marker_start = raw.find(kStartMarker);
  if (marker_start != std::string_view::npos) {
    marker_start += kStartMarker.size();
    size_t marker_end = raw.find(kEndMarker, marker_start);
    if (marker_end != std::string_view::npos) {
      return std::string(raw.substr(marker_start, marker_end - marker_start));
    }
  }

  auto start_html = ParseHeaderOffset(header, "StartHTML:");
  auto end_html = ParseHeaderOffset(header, "EndHTML:");
  if (start_html && end_html && *start_html >= 0 && *end_html >= *start_html &&
      static_cast<size_t>(*end_html) <= raw.size()) {
    const size_t start = static_cast<size_t>(*start_html);
    const size_t end = static_cast<size_t>(*end_html);
    return std::string(raw.substr(start, end - start));
  }

  return std::string(raw);
}

std::string BuildCfHtmlPayload(std::string_view html) {
  constexpr std::string_view kHeaderTemplate =
      "Version:0.9\r\n"
      "StartHTML:0000000000\r\n"
      "EndHTML:0000000000\r\n"
      "StartFragment:0000000000\r\n"
      "EndFragment:0000000000\r\n";
  constexpr std::string_view kPrefix =
      "<html>\r\n<body>\r\n<!--StartFragment-->";
  constexpr std::string_view kSuffix =
      "<!--EndFragment-->\r\n</body>\r\n</html>";

  const size_t start_html = kHeaderTemplate.size();
  const size_t start_fragment = start_html + kPrefix.size();
  const size_t end_fragment = start_fragment + html.size();
  const size_t end_html = end_fragment + kSuffix.size();

  char header[160] = {};
  const int written = std::snprintf(
      header, sizeof(header),
      "Version:0.9\r\n"
      "StartHTML:%010zu\r\n"
      "EndHTML:%010zu\r\n"
      "StartFragment:%010zu\r\n"
      "EndFragment:%010zu\r\n",
      start_html, end_html, start_fragment, end_fragment);

  std::string payload;
  if (written > 0) {
    payload.reserve(static_cast<size_t>(written) + kPrefix.size() +
                    html.size() + kSuffix.size());
    payload.append(header, static_cast<size_t>(written));
  }
  payload.append(kPrefix);
  payload.append(html);
  payload.append(kSuffix);
  return payload;
}

bool SetClipboardGlobalBytes(UINT format, const void* data, size_t size) {
  HGLOBAL handle = GlobalAlloc(GMEM_MOVEABLE | GMEM_ZEROINIT, size);
  if (handle == nullptr) {
    return false;
  }
  {
    ScopedGlobalLock lock(handle);
    if (!lock) {
      GlobalFree(handle);
      return false;
    }
    std::memcpy(lock.data(), data, size);
  }
  if (SetClipboardData(format, handle) == nullptr) {
    GlobalFree(handle);
    return false;
  }
  return true;
}

}  // namespace

HtmlClipboardWin::HtmlClipboardWin(flutter::PluginRegistrarWindows* registrar)
    : registrar_(registrar) {}

void HtmlClipboardWin::Read(
    std::function<void(ErrorOr<std::optional<HtmlClipboardContent>> reply)>
        result) {
  ScopedClipboard clipboard;
  if (!clipboard.Open(GetRootWindow(registrar_))) {
    result(std::optional<HtmlClipboardContent>(std::nullopt));
    return;
  }

  std::optional<std::string> html;
  const UINT cf_html = GetHtmlClipboardFormat();
  if (cf_html != 0 && IsClipboardFormatAvailable(cf_html)) {
    if (HGLOBAL handle = GetClipboardData(cf_html)) {
      const size_t alloc_size = GlobalSize(handle);
      ScopedGlobalLock lock(handle);
      if (lock && alloc_size > 0) {
        const auto* bytes = static_cast<const char*>(lock.data());
        const size_t len = strnlen(bytes, alloc_size);
        if (len > 0) {
          html = ExtractCfHtmlFragment(std::string_view(bytes, len));
        }
      }
    }
  }

  std::optional<std::string> text;
  if (IsClipboardFormatAvailable(CF_UNICODETEXT)) {
    if (HGLOBAL handle = GetClipboardData(CF_UNICODETEXT)) {
      const size_t alloc_size = GlobalSize(handle);
      ScopedGlobalLock lock(handle);
      if (lock && alloc_size >= sizeof(wchar_t)) {
        const auto* chars = static_cast<const wchar_t*>(lock.data());
        const size_t max_chars = alloc_size / sizeof(wchar_t);
        const size_t len = wcsnlen(chars, max_chars);
        text = WideToUtf8(std::wstring_view(chars, len));
      }
    }
  }

  clipboard.Close();

  if (!html.has_value() && !text.has_value()) {
    result(std::optional<HtmlClipboardContent>(std::nullopt));
    return;
  }
  result(std::optional<HtmlClipboardContent>(HtmlClipboardContent(
      text.value_or(""), html.has_value() ? &(*html) : nullptr)));
}

std::optional<FlutterError> HtmlClipboardWin::Write(
    const HtmlClipboardContent& content) {
  ScopedClipboard clipboard;
  if (!clipboard.Open(GetRootWindow(registrar_))) {
    return FlutterError("clipboard_error", FormatWin32Error(GetLastError()));
  }
  if (!EmptyClipboard()) {
    return FlutterError("clipboard_error", FormatWin32Error(GetLastError()));
  }

  std::wstring wide_text = Utf8ToWide(content.text());
  const size_t text_bytes = (wide_text.size() + 1) * sizeof(wchar_t);
  if (!SetClipboardGlobalBytes(CF_UNICODETEXT, wide_text.c_str(), text_bytes)) {
    return FlutterError("clipboard_error", FormatWin32Error(GetLastError()));
  }

  if (const std::string* html = content.html(); html != nullptr) {
    const UINT cf_html = GetHtmlClipboardFormat();
    if (cf_html != 0) {
      std::string cf_payload = BuildCfHtmlPayload(*html);
      if (!SetClipboardGlobalBytes(cf_html, cf_payload.c_str(),
                                   cf_payload.size() + 1)) {
        return FlutterError("clipboard_error",
                            FormatWin32Error(GetLastError()));
      }
    }
  }

  return std::nullopt;
}

}  // namespace moodiary_native
