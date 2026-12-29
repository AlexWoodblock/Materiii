import Importing
import Logging
import SwiftData
import SwiftUI
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    private static let logger = Logger(label: "SceneDelegate")

    var window: UIWindow?
    private var importViewModel: ImportViewModel?
    private var pendingZipURLs: [URL] = []

    func scene(
        _ scene: UIScene,
        willConnectTo _: UISceneSession,
        options: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene,
              let appDelegate = UIApplication.shared.delegate as? AppDelegate,
              let environment = appDelegate.environment
        else {
            return
        }

        for context in options.urlContexts {
            enqueueZipURL(context.url)
        }

        let window = UIWindow(windowScene: windowScene)
        let storedTheme = UserDefaults.standard.string(forKey: AppTheme.storageKey)
        window.overrideUserInterfaceStyle = (storedTheme.flatMap(AppTheme.init(rawValue:)) ?? .system)
            .userInterfaceStyle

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
            let savedState = await stateManager.load()
            let playerViewModel = PlayerViewModel(
                trackFactory: trackFactory,
                stateManager: stateManager,
                savedState: savedState
            )

            window.rootViewController = UIHostingController(
                rootView: PlayerView(
                    viewModel: playerViewModel,
                    metadataCache: cache,
                    libraryIndexer: environment.libraryIndexer
                )
                .environment(importViewModel)
            )
            self.importViewModel = importViewModel
            startPendingZipImports()
            self.window = window
            window.makeKeyAndVisible()
        }
    }

    func scene(
        _: UIScene,
        openURLContexts URLContexts: Set<UIOpenURLContext>
    ) {
        for context in URLContexts {
            enqueueZipURL(context.url)
        }
    }

    func sceneDidEnterBackground(_: UIScene) {
        (UIApplication.shared.delegate as? AppDelegate)?.scheduleBackgroundReindex()
    }

    private func enqueueZipURL(_ url: URL) {
        guard url.pathExtension.lowercased() == "zip" else { return }
        pendingZipURLs.append(url)
        startPendingZipImports()
    }

    private func startPendingZipImports() {
        guard let importViewModel, !pendingZipURLs.isEmpty else { return }
        let urls = pendingZipURLs
        pendingZipURLs.removeAll()
        importViewModel.startZipImport(urls)
    }
}
