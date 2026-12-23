import Logging
import MusicPlayer
import UIKit

// TODOWDB: remember last played playlist, when there's none - show an intro screen or something like that
// TODOWDB: add schematic system images
// TODOWDB: generate the icon for the app
// TODOWDB: add the proper name
// TODOWDB: fix the bug where remote controls do not work
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    #if DEBUG
    private static let logLevel = Logger.Level.debug
    #else
    private static let logLevel = Logger.Level.info
    #endif

    private(set) var environment: AppEnvironment?
    private var reindexScheduler: BackgroundReindexScheduler?

    func application(
        _: UIApplication,
        didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        LoggingSystem.bootstrap { label in
            var handler = StreamLogHandler.standardOutput(label: label)
            handler.logLevel = Self.logLevel
            return handler
        }

        let environment = AppEnvironment()
        self.environment = environment

        let reindexScheduler = BackgroundReindexScheduler(indexer: environment.libraryIndexer)
        self.reindexScheduler = reindexScheduler
        reindexScheduler.register()

        return true
    }

    func scheduleBackgroundReindex() {
        reindexScheduler?.scheduleNext()
    }

    func application(
        _: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
    }
}
