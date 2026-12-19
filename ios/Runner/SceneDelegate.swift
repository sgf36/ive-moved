import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for ctx in connectionOptions.urlContexts {
      NotificationCenter.default.post(
        name: Notification.Name("IMOauthURL"),
        object: ctx.url
      )
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    for ctx in URLContexts {
      NotificationCenter.default.post(
        name: Notification.Name("IMOauthURL"),
        object: ctx.url
      )
    }
  }
}
