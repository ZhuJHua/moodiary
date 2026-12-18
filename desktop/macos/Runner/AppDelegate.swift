import Cocoa
import FlutterMacOS

private let kTitleBarHeight: CGFloat = 40.0

@main
class AppDelegate: FlutterAppDelegate, WindowHost, MacExportHost {
  private var windowEvents: WindowEvents?
  private var sleepObservers: [NSObjectProtocol] = []
  private var trafficLightObservers: [NSObjectProtocol] = []
  private weak var hostWindow: MainFlutterWindow?

  func setupWindowBridge(window: MainFlutterWindow, messenger: FlutterBinaryMessenger) {
    guard windowEvents == nil else { return }
    windowEvents = WindowEvents(binaryMessenger: messenger)
    MacExportHostSetup.setUp(binaryMessenger: messenger, api: self)
    WindowHostSetup.setUp(binaryMessenger: messenger, api: self)

    let workspaceCenter = NSWorkspace.shared.notificationCenter
    let notifySleep: @Sendable (Notification) -> Void = { [weak self] _ in
      Task { @MainActor [weak self] in
        try? await self?.windowEvents?.sleep()
      }
    }
    sleepObservers = [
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
    ]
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

  func publishExport(staged: String, destination: String) throws -> Bool {
    if renamex_np(staged, destination, UInt32(RENAME_EXCL)) == 0 { return true }
    let code = errno
    if code == EEXIST { return false }
    throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
  }

  func replacementDirectory(destination: String) throws -> String {
    try FileManager.default.url(
      for: .itemReplacementDirectory, in: .userDomainMask,
      appropriateFor: URL(fileURLWithPath: destination), create: true
    ).path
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
      Task { @MainActor [weak self, weak window] in
        guard let self, let window else { return }
        self.centerTrafficLights(in: window)
      }
    }
    var observers: [NSObjectProtocol] = [
      center.addObserver(
        forName: NSWindow.didResizeNotification,
        object: window,
        queue: .main,
        using: recenter
      ),
      center.addObserver(
        forName: NSWindow.didEndLiveResizeNotification,
        object: window,
        queue: .main,
        using: recenter
      ),
      center.addObserver(
        forName: NSWindow.didExitFullScreenNotification,
        object: window,
        queue: .main,
        using: recenter
      ),
      center.addObserver(
        forName: NSWindow.didBecomeKeyNotification,
        object: window,
        queue: .main,
        using: recenter
      ),
      center.addObserver(
        forName: NSWindow.didResignKeyNotification,
        object: window,
        queue: .main,
        using: recenter
      ),
    ]
    if let titlebarView = window.standardWindowButton(.closeButton)?.superview {
      titlebarView.postsFrameChangedNotifications = true
      observers.append(
        center.addObserver(
          forName: NSView.frameDidChangeNotification,
          object: titlebarView,
          queue: .main,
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

  override func applicationShouldTerminateAfterLastWindowClosed(
    _ sender: NSApplication
  ) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    // Initial presentation belongs to Dart, even if the Dock is clicked
    // while the first frame is still being prepared.
    guard let window = mainFlutterWindow as? MainFlutterWindow,
          window.hasBeenPresented else { return false }
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    return false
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

  // Pass normal pointer events through to FlutterView; AppKit still delivers
  // dragging callbacks to views registered for dragged types.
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
