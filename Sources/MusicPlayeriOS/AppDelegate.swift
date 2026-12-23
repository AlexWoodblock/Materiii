import Logging
import MusicPlayer
import UIKit

// TODOWDB: add nicer visual flair
// TODOWDB: fix the race condition where music import may not finish sometimes
// TODOWDB: allow queueing the track
// TODOWDB: fix tracks rows not being clickable along the whole width
// TODOWDB: make import animation more appealing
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
