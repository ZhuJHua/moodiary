#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_FILE_STAGING_WIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_FILE_STAGING_WIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <functional>
#include <memory>
#include <optional>
#include <string>

#include "file_staging.g.h"

namespace moodiary_native {

class UiThreadDispatcher;

class FileStagingWin : public file_staging::FileStagingApi {
 public:
  FileStagingWin(flutter::PluginRegistrarWindows* registrar,
                 std::shared_ptr<UiThreadDispatcher> dispatcher);
  ~FileStagingWin() override;

  file_staging::ErrorOr<int64_t> PrepareDownloadDirectory(
      const std::string& path) override;
  file_staging::ErrorOr<std::string> ReplacementDirectory(
      const std::string& destination) override;
  file_staging::ErrorOr<std::optional<std::string>> PublishExport(
      const std::string& staged, const std::string& destination) override;
  void ShowSavePanel(
      const std::string& suggested_name,
      std::function<
          void(file_staging::ErrorOr<std::optional<std::string>> reply)>
          result) override;

 private:
  struct Anchor {
    flutter::PluginRegistrarWindows* registrar = nullptr;
  };

  std::shared_ptr<Anchor> anchor_;
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_FILE_STAGING_WIN_H_
