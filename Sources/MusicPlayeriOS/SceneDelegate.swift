import UIKit
import SwiftUI

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        let viewModel = PlayerViewModel()
        window.rootViewController = UIHostingController(rootView: ContentView(viewModel: viewModel))
        self.window = window
        window.makeKeyAndVisible()

        Task {
            try await viewModel.load()
        }
    }
}