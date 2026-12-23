import Core
import Foundation
import MetadataDB

enum QueueTrackFactoryError: Error {
    case notADirectory
    case noMusicFilesFound
    case folderNotFound
}

class QueueTrackFactory {
    let metadataCache: MetadataCache
    let musicDirectory: URL

    init(metadataCache: MetadataCache, musicDirectory: URL) {
        self.metadataCache = metadataCache
        self.musicDirectory = musicDirectory
    }

    func loadTracks(fromFolderNamed folderName: String, sortByName: Bool = true) async throws -> [QueueTrack] {
        let folderURL = musicDirectory.appendingPathComponent(folderName, isDirectory: true)

        guard FileManager.default.fileExists(atPath: folderURL.path) else {
            throw QueueTrackFactoryError.folderNotFound
        }

        let resourceValues = try folderURL.resourceValues(forKeys: [.isDirectoryKey])
        guard resourceValues.isDirectory == true else {
            throw QueueTrackFactoryError.notADirectory
        }

        let contents = try FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )

        let musicFiles = contents.filter { SystemTypeResolver.resolve(byPath: $0.path) != nil }
            .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })

        guard !musicFiles.isEmpty else {
            throw QueueTrackFactoryError.noMusicFilesFound
        }

        let metadataByURL = try await metadataCache.getMetadata(for: musicFiles)

        let sorted = sortByName
            ? musicFiles.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
            : musicFiles

        return sorted.map { url in
            let metadata = metadataByURL[url] ?? MusicMetadata(
                title: nil,
                author: nil,
                game: nil,
                system: nil,
                duration: nil
            )
            return QueueTrack(
                url: url,
                title: metadata.title ?? url.deletingPathExtension().lastPathComponent,
                author: metadata.author ?? ""
            )
        }
    }

    func loadTracks(from urls: [URL]) async -> [QueueTrack] {
        guard !urls.isEmpty else { return [] }
        let metadataByURL = await (try? metadataCache.getMetadata(for: urls)) ?? [:]
        return urls.map { url in
            let metadata = metadataByURL[url] ?? MusicMetadata(
                title: nil,
                author: nil,
                game: nil,
                system: nil,
                duration: nil
            )
            return QueueTrack(
                url: url,
                title: metadata.title ?? url.deletingPathExtension().lastPathComponent,
                author: metadata.author ?? ""
            )
        }
    }
}
