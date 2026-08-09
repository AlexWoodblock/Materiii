import Core
import CoreData
import Importing
import MetadataDB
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

        let musicDirectory = (try? FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        .appendingPathComponent(ImportStyles.musicDirectoryName, isDirectory: true)) ?? FileManager.default
                .temporaryDirectory

        Task {
            let container: NSPersistentContainer
            do {
                container = try await MetadataPersistentContainer.make()
            } catch {
                window.rootViewController = UIHostingController(
                    rootView: Text(String(
                        format: String(localized: "error.databaseInitFailed"),
                        error.localizedDescription
                    ))
                )
                self.window = window
                window.makeKeyAndVisible()
                return
            }

            let cache = MetadataCache(resolver: MusicPlayerMetadataResolver(), container: container)
            let trackFactory = QueueTrackFactory(metadataCache: cache, musicDirectory: musicDirectory)
            let importer = Importer(metadataCache: cache, musicDirectory: musicDirectory)
            let importViewModel = ImportViewModel(importer: importer)
            let playerViewModel = PlayerViewModel(trackFactory: trackFactory)

            window.rootViewController = UIHostingController(
                rootView: PlayerView(viewModel: playerViewModel)
                    .environment(importViewModel)
            )
            self.window = window
            window.makeKeyAndVisible()
        }
    }
}
