import Importing
import Logging
import SwiftData
import SwiftUI
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    private static let logger = Logger(label: "SceneDelegate")

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo _: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        guard let appDelegate = UIApplication.shared.delegate as? AppDelegate,
              let environment = appDelegate.environment
        else {
            return
        }

        let window = UIWindow(windowScene: windowScene)

        let musicDirectory = environment.musicDirectory
        let cache = environment.metadataCache

        Task {
            let playbackStateContainer: ModelContainer
            do {
                playbackStateContainer = try ModelContainer(for: PlaybackStateModel.self)
            } catch {
                Self.logger.error("Failed to create playback state container", metadata: [
                    "error": .string(error.localizedDescription),
                ])
                fatalError("Failed to create playback state container")
            }

            let trackFactory = QueueTrackFactory(metadataCache: cache, musicDirectory: musicDirectory)
            let importer = Importer(metadataCache: cache, musicDirectory: musicDirectory)
            let importViewModel = ImportViewModel(importer: importer)
            let stateManager = PlaybackStateManager(modelContainer: playbackStateContainer)
            let playerViewModel = PlayerViewModel(trackFactory: trackFactory, stateManager: stateManager)

            window.rootViewController = UIHostingController(
                rootView: PlayerView(viewModel: playerViewModel, metadataCache: cache)
                    .environment(importViewModel)
            )
            self.window = window
            window.makeKeyAndVisible()
        }
    }

    func sceneDidEnterBackground(_: UIScene) {
        (UIApplication.shared.delegate as? AppDelegate)?.scheduleBackgroundReindex()
    }
}
