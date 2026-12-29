import Core
import Foundation
import Logging
import MetadataDB

public actor MusicLibraryIndexer {
    private static let logger = Logger(label: "MusicLibraryIndexer")

    private let metadataCache: MetadataCache
    private let musicDirectory: URL

    public init(metadataCache: MetadataCache, musicDirectory: URL) {
        self.metadataCache = metadataCache
        self.musicDirectory = musicDirectory
    }

    @discardableResult
    public func reindexMissingFiles(dropStaleEntries: Bool = true) async throws -> [URL] {
        try Task.checkCancellation()

        let files = try musicFiles()
        if dropStaleEntries {
            let removedCount = try await metadataCache.removeStaleMetadata(keeping: files)
            if removedCount > 0 {
                Self.logger.debug("Removed \(removedCount) stale metadata entries")
            }
        }

        guard !files.isEmpty else {
            Self.logger.debug("No music files found in music directory")
            return []
        }

        Self.logger.debug("Scanning complete: \(files.count) music files found")
        let indexed = try await metadataCache.performIndexing(files: files)
        Self.logger.info("Reindexing complete: \(indexed.count) of \(files.count) files indexed")
        return indexed
    }

    private func musicFiles() throws -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: musicDirectory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var files: [URL] = []
        for case let url as URL in enumerator {
            try Task.checkCancellation()
            let isRegularFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            guard isRegularFile, SystemTypeResolver.resolve(byPath: url.path) != nil else {
                continue
            }
            files.append(url)
        }
        return files
    }
}
