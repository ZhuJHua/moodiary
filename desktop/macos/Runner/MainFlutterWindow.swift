import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private(set) var hasBeenPresented = false

  override func becomeKey() {
    super.becomeKey()
    if alphaValue > 0 {
      hasBeenPresented = true
    }
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    let level: CGFloat = dark ? 17.0 / 255 : 1
    let canvas = NSColor(srgbRed: level, green: level, blue: level, alpha: 1)
    backgroundColor = canvas

    flutterViewController.backgroundColor = canvas
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: false)

    RegisterGeneratedPlugins(registry: flutterViewController)
    (NSApp.delegate as? AppDelegate)?.setupWindowBridge(
      window: self, messenger: flutterViewController.engine.binaryMessenger
    )

    // Flutter normally starts the engine in viewWillAppear, but this window
    // stays hidden until Dart restores its bounds and prepares the first frame.
    flutterViewController.engine.run(withEntrypoint: nil)

    super.awakeFromNib()
  }
}
