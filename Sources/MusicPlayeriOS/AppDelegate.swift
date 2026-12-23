import Logging
import MusicPlayer
import UIKit

// TODOWDB: add periodic reindexing using BGProcessingTask
// TODOWDB: remember last played playlist, when there's none - show an intro screen or something like that
// TODOWDB: reset remote metadata when broken file is being played
// TODOWDB: fix psflib not being copied for test data
// TODOWDB: fix filenames being displayed in the queue view
// TODOWDB: do not start playing the file upon reopening the player
// TODOWDB: make provisioning profiles management more mature than just automatic
// TODOWDB: "Shuffle All" and "Play All" buttons are not pressable across whole width
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    #if DEBUG
    private static let logLevel = Logger.Level.debug
    #else
    private static let logLevel = Logger.Level.info
    #endif

    func application(
        _: UIApplication,
        didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        LoggingSystem.bootstrap { label in
            var handler = StreamLogHandler.standardOutput(label: label)
            handler.logLevel = Self.logLevel
            return handler
        }
        return true
    }

    func application(
        _: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
    }
}
