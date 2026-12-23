import Cocoa
import FlutterMacOS

private let kTitleBarHeight: CGFloat = 40.0

@main
class AppDelegate: FlutterAppDelegate, WindowHost {
  private var windowEvents: WindowEvents?
  private var sleepObservers: [NSObjectProtocol] = []
  private var trafficLightObservers: [NSObjectProtocol] = []
  private weak var hostWindow: MainFlutterWindow?
  private var exitPending = false

  func setupWindowBridge(window: MainFlutterWindow, messenger: FlutterBinaryMessenger) {
    guard windowEvents == nil else { return }
    windowEvents = WindowEvents(binaryMessenger: messenger)
    WindowHostSetup.setUp(binaryMessenger: messenger, api: self)

    let workspaceCenter = NSWorkspace.shared.notificationCenter
    let notifySleep: @Sendable (Notification) -> Void = { [weak self] _ in
      Task { @MainActor [weak self] in
        try? await self?.windowEvents?.sleep()
      }
    }
    sleepObservers = [
      workspaceCenter.addObserver(
        forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main
      ) { [weak self] _ in
        Task { @MainActor [weak self] in try? await self?.windowEvents?.sessionEnding() }
      },
      workspaceCenter.addObserver(
        forName: NSWorkspace.willSleepNotification,
        object: nil,
        queue: .main,
        using: notifySleep
      ),
      workspaceCenter.addObserver(
        forName: NSWorkspace.screensDidSleepNotification,
        object: nil,
        queue: .main,
        using: notifySleep
      ),
      DistributedNotificationCenter.default().addObserver(
        forName: Notification.Name("com.apple.screenIsLocked"),
        object: nil,
        queue: .main,
        using: notifySleep
      ),
    ]
    NotificationCenter.default.addObserver(
      self, selector: #selector(revealPresentedWindow(_:)),
      name: Notification.Name("moodiary.revealWindow"), object: nil
    )
    hostWindow = window
    guard let contentView = window.contentView else { return }
    let dropView = FileDropTargetView(frame: contentView.bounds) { [weak self] phase, x, y, paths in
      Task { @MainActor [weak self] in
        guard let events = self?.windowEvents else { return }
        switch phase {
        case .enter: try? await events.dragEntered(x: x, y: y, paths: paths)
        case .update: try? await events.dragUpdated(x: x, y: y, paths: paths)
        case .exit: try? await events.dragExited()
        case .drop: try? await events.filesDropped(x: x, y: y, paths: paths)
        }
      }
    }
    dropView.autoresizingMask = [.width, .height]
    contentView.addSubview(dropView, positioned: .above, relativeTo: nil)
  }

  func workAreas() throws -> [WindowWorkArea] {
    guard let primary = NSScreen.screens.first?.frame else { return [] }
    return NSScreen.screens.map { screen in
      let frame = screen.visibleFrame
      return WindowWorkArea(
        left: frame.minX - primary.minX, top: primary.maxY - frame.maxY,
        width: frame.width, height: frame.height)
    }
  }

  func setAppearance(dark: Bool) throws {
    NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
  }

  func handle() throws -> Int64 {
    guard let window = hostWindow else { throw CocoaError(.coderValueNotFound) }
    installTrafficLightCentering(for: window)
    return Int64(Int(bitPattern: Unmanaged.passUnretained(window).toOpaque()))
  }

  private func installTrafficLightCentering(for window: NSWindow) {
    centerTrafficLights(in: window)
    guard trafficLightObservers.isEmpty else { return }

    let center = NotificationCenter.default
    let recenter: @Sendable (Notification) -> Void = { [weak self, weak window] _ in
      // AppKit resets button frames during resize. Recenter before the window paints.
      MainActor.assumeIsolated {
        guard let self, let window else { return }
        self.centerTrafficLights(in: window)
      }
    }
    let notifications = [
      NSWindow.didResizeNotification,
      NSWindow.didEndLiveResizeNotification,
      NSWindow.didExitFullScreenNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification,
    ]
    var observers = notifications.map {
      center.addObserver(forName: $0, object: window, queue: nil, using: recenter)
    }
    if let titlebarView = window.standardWindowButton(.closeButton)?.superview {
      titlebarView.postsFrameChangedNotifications = true
      observers.append(
        center.addObserver(
          forName: NSView.frameDidChangeNotification,
          object: titlebarView,
          queue: nil,
          using: recenter
        )
      )
    }
    trafficLightObservers = observers
  }

  private func centerTrafficLights(in window: NSWindow) {
    guard !window.styleMask.contains(.fullScreen) else { return }
    let types: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    let buttons = types.compactMap { window.standardWindowButton($0) }
    guard let titlebarView = buttons.first?.superview else { return }

    let barHeight = titlebarView.bounds.height
    guard barHeight > 0 else { return }
    for button in buttons {
      let buttonHeight = button.frame.height
      let desiredY: CGFloat
      if titlebarView.isFlipped {
        desiredY = (kTitleBarHeight - buttonHeight) / 2.0
      } else {
        desiredY = barHeight - (kTitleBarHeight / 2.0) - (buttonHeight / 2.0)
      }
      let clampedY = max(0, min(desiredY, barHeight - buttonHeight))
      if abs(button.frame.origin.y - clampedY) > 0.5 {
        button.setFrameOrigin(NSPoint(x: button.frame.origin.x, y: clampedY))
      }
    }
  }

  // Flutter lets a second request through while the first is still unanswered.
  override func applicationShouldTerminate(
    _ sender: NSApplication
  ) -> NSApplication.TerminateReply {
    if exitPending { return .terminateCancel }
    let reply = super.applicationShouldTerminate(sender)
    exitPending = reply == .terminateCancel
    return reply
  }

  func exitAnswered() throws {
    exitPending = false
  }

  override func applicationShouldTerminateAfterLastWindowClosed(
    _ sender: NSApplication
  ) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    revealPresentedWindow()
    return false
  }

  @objc private func revealPresentedWindow(_ notification: Notification? = nil) {
    guard let window = mainFlutterWindow as? MainFlutterWindow,
          window.hasBeenPresented else { return }
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
  }

  override func applicationSupportsSecureRestorableState(
    _ app: NSApplication
  ) -> Bool {
    return true
  }
}

private final class FileDropTargetView: NSView {
  enum Phase { case enter, update, exit, drop }
  private var paths: [String] = []
  private let onDrag: (Phase, Double, Double, [String]) -> Void

  init(
    frame frameRect: NSRect,
    onDrag: @escaping (Phase, Double, Double, [String]) -> Void
  ) {
    self.onDrag = onDrag
    super.init(frame: frameRect)
    registerForDraggedTypes([.fileURL])
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // Pass pointer events to FlutterView; dragging callbacks still arrive.
  override func hitTest(_ point: NSPoint) -> NSView? {
    return nil
  }

  private func files(_ sender: NSDraggingInfo) -> [String] {
    let urls = sender.draggingPasteboard.readObjects(
      forClasses: [NSURL.self],
      options: [.urlReadingFileURLsOnly: true]
    ) as? [URL] ?? []
    return urls.filter(\.isFileURL).map(\.path)
  }

  private func send(_ phase: Phase, _ sender: NSDraggingInfo) -> NSDragOperation {
    guard !paths.isEmpty else { return [] }
    let point = convert(sender.draggingLocation, from: nil)
    onDrag(phase, Double(point.x), Double(bounds.height - point.y), paths)
    return .copy
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    paths = files(sender)
    return send(.enter, sender)
  }

  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    return send(.update, sender)
  }

  override func draggingExited(_ sender: NSDraggingInfo?) {
    paths = []
    onDrag(.exit, 0, 0, [])
  }

  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    defer { paths = [] }
    paths = files(sender)
    guard !paths.isEmpty else {
      draggingExited(sender)
      return false
    }
    return send(.drop, sender) == .copy
  }
}
