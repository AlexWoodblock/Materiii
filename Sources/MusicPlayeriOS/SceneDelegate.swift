import Core
import Importing
import Logging
import MetadataDB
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

        let window = UIWindow(windowScene: windowScene)

        let musicDirectory = (try? FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        .appendingPathComponent(ImportStyles.musicDirectoryName, isDirectory: true)) ?? FileManager.default
                .temporaryDirectory

        Task {
            let container: ModelContainer
            do {
                container = try MetadataModelContainer.make()
            } catch let persistentContainerError {
                Self.logger.error("Failed to create persistent container", metadata: [
                    "error": .string(persistentContainerError.localizedDescription),
                ])

                fatalError("Failed to create persistent container")
            }

            let playbackStateContainer: ModelContainer
            do {
                playbackStateContainer = try ModelContainer(for: PlaybackStateModel.self)
            } catch {
                Self.logger.error("Failed to create playback state container", metadata: [
                    "error": .string(error.localizedDescription),
                ])
                fatalError("Failed to create playback state container")
            }

            let cache = MetadataCache(
                resolver: MusicPlayerMetadataResolver(),
                modelContainer: container,
                musicDirectory: musicDirectory
            )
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
}
