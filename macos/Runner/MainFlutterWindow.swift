import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // Unified titlebar + sidebar, same pattern as Things, Craft, 1Password.
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    styleMask.insert(.fullSizeContentView)
    isMovableByWindowBackground = false
    appearance = NSAppearance(named: .darkAqua)
    backgroundColor = NSColor(
      calibratedRed: 9 / 255,
      green: 9 / 255,
      blue: 11 / 255,
      alpha: 1
    )
    minSize = NSSize(width: 960, height: 640)
    setContentSize(NSSize(width: 1280, height: 840))
    center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
