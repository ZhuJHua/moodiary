#include "moodiary_native_plugin.h"

#include "file_staging.g.h"
#include "file_staging_win.h"
#include "html_clipboard.g.h"
#include "html_clipboard_win.h"
#include "image_transfer.g.h"
#include "image_transfer_win.h"
#include "location.g.h"
#include "location_win.h"
#include "notification_permission.g.h"
#include "notification_permission_win.h"
#include "reminder_notifications.g.h"
#include "reminder_notifications_win.h"
#include "win_utils.h"

namespace moodiary_native {

void MoodiaryNativePlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  registrar->AddPlugin(std::make_unique<MoodiaryNativePlugin>(registrar));
}

MoodiaryNativePlugin::MoodiaryNativePlugin(
    flutter::PluginRegistrarWindows* registrar)
    : dispatcher_(UiThreadDispatcher::Create()),
      file_staging_(std::make_unique<FileStagingWin>(registrar, dispatcher_)),
      html_clipboard_(std::make_unique<HtmlClipboardWin>(registrar)),
      image_transfer_(
          std::make_unique<ImageTransferWin>(registrar, dispatcher_)),
      location_(std::make_unique<LocationWin>(dispatcher_)),
      notification_permission_(
          std::make_unique<NotificationPermissionWin>(dispatcher_)),
      reminder_notifications_(
          std::make_unique<ReminderNotificationsWin>(registrar, dispatcher_)) {
  auto* messenger = registrar->messenger();
  file_staging::FileStagingApi::SetUp(messenger, file_staging_.get());
  html_clipboard::HtmlClipboardApi::SetUp(messenger, html_clipboard_.get());
  image_transfer::ImageTransferApi::SetUp(messenger, image_transfer_.get());
  location::LocationApi::SetUp(messenger, location_.get());
  notification_permission::NotificationPermissionApi::SetUp(
      messenger, notification_permission_.get());
  reminder_notifications::ReminderNotificationsApi::SetUp(
      messenger, reminder_notifications_.get());
}

MoodiaryNativePlugin::~MoodiaryNativePlugin() {
  // Flutter detaches the messenger before destroying plugins; do not unregister
  // channels here or FlutterDesktopMessengerSetCallback will dereference null.
  reminder_notifications_.reset();
  notification_permission_.reset();
  location_.reset();
  image_transfer_.reset();
  html_clipboard_.reset();
  file_staging_.reset();
  // Destroy the dispatcher HWND on the UI thread after handlers release it.
  if (dispatcher_) {
    dispatcher_->Shutdown();
  }
}

}  // namespace moodiary_native
