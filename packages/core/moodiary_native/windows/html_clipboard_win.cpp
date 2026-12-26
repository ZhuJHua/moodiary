#include "html_clipboard_win.h"

#include <charconv>
#include <cstdio>
#include <cstring>
#include <optional>
#include <string>
#include <string_view>

#include "win_utils.h"

namespace moodiary_native {

namespace {

using html_clipboard::ErrorOr;
using html_clipboard::FlutterError;
using html_clipboard::HtmlClipboardContent;

std::optional<size_t> ParseHeaderOffset(std::string_view header,
                                        std::string_view key) {
  for (size_t pos = 0; pos < header.size();) {
    size_t end = header.find('\n', pos);
    if (end == std::string_view::npos) end = header.size();
    std::string_view line = header.substr(pos, end - pos);
    pos = end + 1;
    if (!line.empty() && line.back() == '\r') line.remove_suffix(1);
    if (line.size() >= key.size() &&
        _strnicmp(line.data(), key.data(), key.size()) == 0) {
      std::string_view val = line.substr(key.size());
      while (!val.empty() && (val.front() == ' ' || val.front() == '\t')) {
        val.remove_prefix(1);
      }
      int64_t parsed = -1;
      auto [ptr, ec] =
          std::from_chars(val.data(), val.data() + val.size(), parsed);
      if (ec == std::errc{} && ptr != val.data() && parsed >= 0) {
        return static_cast<size_t>(parsed);
      }
    }
  }
  return std::nullopt;
}

std::string ExtractCfHtmlFragment(std::string_view raw) {
  // CF_HTML headers precede the first '<' tag.
  size_t header_end = raw.find('<');
  std::string_view header =
      header_end == std::string_view::npos ? raw : raw.substr(0, header_end);

  auto slice = [&](std::string_view start_key,
                   std::string_view end_key) -> std::optional<std::string> {
    auto s = ParseHeaderOffset(header, start_key);
    auto e = ParseHeaderOffset(header, end_key);
    if (s && e && *e >= *s && *e <= raw.size()) {
      return std::string(raw.substr(*s, *e - *s));
    }
    return std::nullopt;
  };

  if (auto frag = slice("StartFragment:", "EndFragment:")) return *frag;

  constexpr std::string_view kStartMarker = "<!--StartFragment-->";
  constexpr std::string_view kEndMarker = "<!--EndFragment-->";
  if (size_t start = raw.find(kStartMarker); start != std::string_view::npos) {
    start += kStartMarker.size();
    if (size_t end = raw.find(kEndMarker, start);
        end != std::string_view::npos) {
      return std::string(raw.substr(start, end - start));
    }
  }

  if (auto doc = slice("StartHTML:", "EndHTML:")) return *doc;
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
  const size_t start_frag = start_html + kPrefix.size();
  const size_t end_frag = start_frag + html.size();
  const size_t end_html = end_frag + kSuffix.size();

  char header[160];
  const int written = std::snprintf(
      header, sizeof(header),
      "Version:0.9\r\n"
      "StartHTML:%010zu\r\n"
      "EndHTML:%010zu\r\n"
      "StartFragment:%010zu\r\n"
      "EndFragment:%010zu\r\n",
      start_html, end_html, start_frag, end_frag);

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
  if (const UINT cf_html = HtmlClipboardFormat();
      cf_html != 0 && IsClipboardFormatAvailable(cf_html)) {
    if (HGLOBAL handle = GetClipboardData(cf_html)) {
      const size_t alloc_size = GlobalSize(handle);
      ScopedGlobalLock lock(handle);
      if (lock && alloc_size > 0) {
        const auto* bytes = static_cast<const char*>(lock.data());
        if (const size_t len = strnlen(bytes, alloc_size); len > 0) {
          html = ExtractCfHtmlFragment({bytes, len});
        }
      }
    }
  }

  std::optional<std::string> text;
  if (auto wide = ReadClipboardText()) {
    text = WideToUtf8(*wide);
  }
  clipboard.Close();

  if (!html && !text) {
    result(std::optional<HtmlClipboardContent>(std::nullopt));
    return;
  }
  result(std::optional<HtmlClipboardContent>(
      HtmlClipboardContent(text.value_or(""), html ? &*html : nullptr)));
}

std::optional<FlutterError> HtmlClipboardWin::Write(
    const HtmlClipboardContent& content) {
  auto fail = [] {
    return FlutterError("clipboard_error", FormatWin32Error(GetLastError()));
  };
  ScopedClipboard clipboard;
  if (!clipboard.Open(GetRootWindow(registrar_)) || !EmptyClipboard()) {
    return fail();
  }

  std::wstring wide_text = Utf8ToWide(content.text());
  if (!SetClipboardBytes(CF_UNICODETEXT, wide_text.c_str(),
                         (wide_text.size() + 1) * sizeof(wchar_t))) {
    return fail();
  }

  if (const std::string* html = content.html()) {
    if (const UINT cf_html = HtmlClipboardFormat(); cf_html != 0) {
      std::string payload = BuildCfHtmlPayload(*html);
      if (!SetClipboardBytes(cf_html, payload.c_str(), payload.size() + 1)) {
        return fail();
      }
    }
  }
  return std::nullopt;
}

}  // namespace moodiary_native
