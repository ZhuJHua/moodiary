#include "html_clipboard_win.h"

#include <charconv>
#include <cstdio>
#include <optional>
#include <string>
#include <string_view>

#include "win_utils.h"

namespace moodiary_native {

namespace {

using html_clipboard::ErrorOr;
using html_clipboard::FlutterError;
using html_clipboard::HtmlClipboardContent;

std::optional<size_t> HeaderOffset(std::string_view raw,
                                   std::string_view key) {
  const size_t pos = raw.find(key);
  if (pos == std::string_view::npos) return std::nullopt;
  size_t offset = 0;
  const auto [_, ec] = std::from_chars(raw.data() + pos + key.size(),
                                       raw.data() + raw.size(), offset);
  if (ec != std::errc{}) return std::nullopt;
  return offset;
}

std::optional<std::string> ExtractCfHtmlFragment(std::string_view raw) {
  const auto start = HeaderOffset(raw, "StartFragment:");
  const auto end = HeaderOffset(raw, "EndFragment:");
  if (!start || !end || *start > *end || *end > raw.size()) return std::nullopt;
  return std::string(raw.substr(*start, *end - *start));
}

std::string BuildCfHtmlPayload(std::string_view html) {
  constexpr char kHeader[] =
      "Version:0.9\r\n"
      "StartHTML:%010zu\r\n"
      "EndHTML:%010zu\r\n"
      "StartFragment:%010zu\r\n"
      "EndFragment:%010zu\r\n";
  constexpr std::string_view kPrefix =
      "<html>\r\n<body>\r\n<!--StartFragment-->";
  constexpr std::string_view kSuffix =
      "<!--EndFragment-->\r\n</body>\r\n</html>";

  // Each six-character %010zu prints ten digits.
  constexpr size_t start_html = sizeof(kHeader) - 1 + 4 * 4;
  constexpr size_t start_frag = start_html + kPrefix.size();
  const size_t end_frag = start_frag + html.size();
  const size_t end_html = end_frag + kSuffix.size();

  std::string payload(start_html, '\0');
  std::snprintf(payload.data(), payload.size() + 1, kHeader, start_html,
                end_html, start_frag, end_frag);
  payload.append(kPrefix).append(html).append(kSuffix);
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
  if (const auto raw = GetClipboardBytes(HtmlClipboardFormat()); !raw.empty()) {
    html = ExtractCfHtmlFragment(
        {reinterpret_cast<const char*>(raw.data()), raw.size()});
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
