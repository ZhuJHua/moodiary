#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_IMAGE_TRANSFER_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_IMAGE_TRANSFER_WIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "image_transfer.g.h"

namespace moodiary_native {

class UiThreadDispatcher;

class ImageTransferWin : public image_transfer::ImageTransferApi {
 public:
  ImageTransferWin(flutter::PluginRegistrarWindows* registrar,
                   std::shared_ptr<UiThreadDispatcher> dispatcher);
  ~ImageTransferWin() override;

  void ReadContentUri(
      const std::string& uri,
      std::function<void(
          image_transfer::ErrorOr<std::optional<std::vector<uint8_t>>> reply)>
          result) override;
  void ReadClipboardImages(
      const int64_t* max_count,
      std::function<void(image_transfer::ErrorOr<::flutter::EncodableList> reply)>
          result) override;
  void WriteClipboardImage(
      const std::string& path,
      std::function<void(image_transfer::ErrorOr<bool> reply)> result) override;

 private:
  struct Anchor {
    flutter::PluginRegistrarWindows* registrar = nullptr;
  };

  std::shared_ptr<Anchor> anchor_;
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_IMAGE_TRANSFER_WIN_H_
