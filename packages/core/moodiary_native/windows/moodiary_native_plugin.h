#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_PLUGIN_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_PLUGIN_H_

#include <flutter/plugin_registrar_windows.h>

#include <memory>

namespace moodiary_native {

class FileStagingWin;
class HtmlClipboardWin;
class ImageTransferWin;
class LocationWin;
class NotificationPermissionWin;
class ReminderNotificationsWin;
class UiThreadDispatcher;

class MoodiaryNativePlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit MoodiaryNativePlugin(flutter::PluginRegistrarWindows* registrar);
  ~MoodiaryNativePlugin() override;

  MoodiaryNativePlugin(const MoodiaryNativePlugin&) = delete;
  MoodiaryNativePlugin& operator=(const MoodiaryNativePlugin&) = delete;

 private:
  flutter::BinaryMessenger* messenger_ = nullptr;
  std::shared_ptr<UiThreadDispatcher> dispatcher_;
  std::unique_ptr<FileStagingWin> file_staging_;
  std::unique_ptr<HtmlClipboardWin> html_clipboard_;
  std::unique_ptr<ImageTransferWin> image_transfer_;
  std::unique_ptr<LocationWin> location_;
  std::unique_ptr<NotificationPermissionWin> notification_permission_;
  std::unique_ptr<ReminderNotificationsWin> reminder_notifications_;
};

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_PLUGIN_H_
