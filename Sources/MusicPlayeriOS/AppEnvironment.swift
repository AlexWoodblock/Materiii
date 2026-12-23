import Foundation
import Importing
import Logging
import MetadataDB
import SwiftData

final class AppEnvironment {
    private static let logger = Logger(label: "AppEnvironment")

    let musicDirectory: URL
    let metadataCache: MetadataCache
    let libraryIndexer: MusicLibraryIndexer

    init() {
        let musicDirectory = Self.makeMusicDirectory()
        let container: ModelContainer
        do {
            container = try MetadataModelContainer.make()
        } catch {
            Self.logger.error("Failed to create persistent container", metadata: [
                "error": .string(error.localizedDescription),
            ])
            fatalError("Failed to create persistent container")
        }

        let cache = MetadataCache(
            resolver: MusicPlayerMetadataResolver(),
            modelContainer: container,
            musicDirectory: musicDirectory
        )

        self.musicDirectory = musicDirectory
        metadataCache = cache
        libraryIndexer = MusicLibraryIndexer(metadataCache: cache, musicDirectory: musicDirectory)
    }

    private static func makeMusicDirectory() -> URL {
        let documentsDirectory = (try? FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory

        return documentsDirectory.appendingPathComponent(ImportStyles.musicDirectoryName, isDirectory: true)
    }
}
