#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_HTML_CLIPBOARD_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_HTML_CLIPBOARD_WIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <functional>
#include <optional>

#include "html_clipboard.g.h"

namespace moodiary_native {

class HtmlClipboardWin : public html_clipboard::HtmlClipboardApi {
 public:
  explicit HtmlClipboardWin(flutter::PluginRegistrarWindows* registrar);
  ~HtmlClipboardWin() override = default;

  void Read(
      std::function<void(
          html_clipboard::ErrorOr<std::optional<html_clipboard::HtmlClipboardContent>>
              reply)>
          result) override;
  std::optional<html_clipboard::FlutterError> Write(
      const html_clipboard::HtmlClipboardContent& content) override;

 private:
  flutter::PluginRegistrarWindows* registrar_ = nullptr;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_HTML_CLIPBOARD_WIN_H_
