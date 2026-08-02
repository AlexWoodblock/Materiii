import SwiftUI
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo _: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)

        let viewModel = PlayerViewModel()

        window.rootViewController = UIHostingController(rootView: PlayerView(viewModel: viewModel))

        self.window = window
        window.makeKeyAndVisible()
    }
}
