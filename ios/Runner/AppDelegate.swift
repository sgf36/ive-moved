import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static var oauthChannel: FlutterMethodChannel?
  private static var pendingUrl: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    NotificationCenter.default.addObserver(
      forName: Notification.Name("IMOauthURL"),
      object: nil,
      queue: .main
    ) { note in
      guard let url = note.object as? URL else { return }
      AppDelegate.deliver(url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(
      name: "com.ivemoved.app/oauth",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "open", let raw = call.arguments as? String,
        let url = URL(string: raw)
      {
        UIApplication.shared.open(url)
        result(nil)
      } else if call.method == "drain" {
        result(AppDelegate.pendingUrl)
        AppDelegate.pendingUrl = nil
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    AppDelegate.oauthChannel = channel
    if let pending = AppDelegate.pendingUrl {
      channel.invokeMethod("uri", arguments: pending)
      AppDelegate.pendingUrl = nil
    }
  }

  static func deliver(_ url: URL) {
    if let channel = oauthChannel {
      channel.invokeMethod("uri", arguments: url.absoluteString)
    } else {
      pendingUrl = url.absoluteString
    }
  }
}
