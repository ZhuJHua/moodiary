#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
import AppKit
#endif
import UserNotifications

public class MoodiaryNativePlugin: NSObject, FlutterPlugin {
  #if os(iOS)
  private let photos: PhotoLibrary
  #endif
  private let reminders: ReminderNotifications

  private init(messenger: FlutterBinaryMessenger) {
    #if os(iOS)
    photos = PhotoLibrary(messenger: messenger)
    #endif
    reminders = ReminderNotifications(messenger: messenger)
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
    let messenger = registrar.messenger()
    #elseif os(macOS)
    let messenger = registrar.messenger
    #endif
    let plugin = MoodiaryNativePlugin(messenger: messenger)
    registrar.publish(plugin)
    NotificationPermissionApiSetup.setUp(binaryMessenger: messenger, api: NotificationPermission())
    LocationApiSetup.setUp(binaryMessenger: messenger, api: DeviceLocation())
    ReminderNotificationsApiSetup.setUp(binaryMessenger: messenger, api: plugin.reminders)
    HtmlClipboardApiSetup.setUp(binaryMessenger: messenger, api: HtmlClipboard())
    ImageTransferApiSetup.setUp(binaryMessenger: messenger, api: ImageTransfer())
    FileStagingApiSetup.setUp(binaryMessenger: messenger, api: FileStaging())
    #if os(iOS)
    PhotoLibraryApiSetup.setUp(binaryMessenger: messenger, api: plugin.photos)
    registrar.addApplicationDelegate(plugin)
    registrar.addSceneDelegate(plugin)
    KeyboardHeightStreamHandler.register(with: messenger, streamHandler: KeyboardHeight())
    SystemPasteApiSetup.setUp(binaryMessenger: messenger, api: SystemPaste(messenger: messenger))
    #elseif os(macOS)
    UNUserNotificationCenter.current().delegate = plugin
    #endif
  }

  #if os(iOS)
  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    photos.detach()
    reminders.detach()
  }
  #endif

  public func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler(ReminderNotifications.owns(notification) ? [.banner, .list, .sound] : [])
  }

  public func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    #if os(macOS)
    DispatchQueue.main.async {
      self.handle(response)
      completionHandler()
    }
    #else
    handle(response)
    completionHandler()
    #endif
  }

  #if os(iOS)
  public func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let response = connectionOptions?.notificationResponse else { return false }
    return handle(response)
  }

  #endif

  @discardableResult private func handle(_ response: UNNotificationResponse) -> Bool {
    guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
      ReminderNotifications.owns(response.notification) else { return false }
    #if os(macOS)
    NSApp.activate(ignoringOtherApps: true)
    #endif
    ReminderNotifications.receive(response.notification)
    #if os(macOS)
    NotificationCenter.default.post(name: Notification.Name("moodiary.revealWindow"), object: nil)
    #endif
    return true
  }
}

#if os(iOS)
extension MoodiaryNativePlugin: FlutterSceneLifeCycleDelegate {}
#elseif os(macOS)
extension MoodiaryNativePlugin: UNUserNotificationCenterDelegate {}
#endif
