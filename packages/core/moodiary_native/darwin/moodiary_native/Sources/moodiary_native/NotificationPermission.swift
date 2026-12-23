#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif
import UserNotifications

final class NotificationPermission: NotificationPermissionApi {
  private let center = UNUserNotificationCenter.current()

  func isEnabled() async -> Bool {
    let settings = await center.notificationSettings()
    switch settings.authorizationStatus {
    case .authorized, .provisional: return true
    #if os(iOS)
    case .ephemeral: return true
    #endif
    default: return false
    }
  }

  @MainActor func request() async throws -> Bool {
    #if os(macOS)
    NSApp.activate(ignoringOtherApps: true)
    #endif
    _ = try await center.requestAuthorization(options: [.alert, .sound])
    return await isEnabled()
  }

  func openSettings() {
    DispatchQueue.main.async {
      #if os(macOS)
      if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
        NSWorkspace.shared.open(url)
      }
      #else
      if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
        UIApplication.shared.open(url)
      }
      #endif
    }
  }
}
