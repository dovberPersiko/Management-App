import DedicationsKit
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let scene = scene as? UIWindowScene, let client = DemoClient.make(language: "he")
        else {
            return
        }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = DedicationsViewController(
            client: client, placement: .dedicationsScreen, style: CardDedicationRowStyle())
        window.makeKeyAndVisible()
        self.window = window
    }
}
