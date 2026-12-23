import Core
import Foundation
import MetadataDB
import Observation

@Observable
final class FileBrowserViewModel {
    private let metadataCache: MetadataCache
    private let trackFactory: QueueTrackFactory
    private(set) var folders: [String] = []
    private(set) var tracks: [String: [URL]] = [:]
    private(set) var trackMetadata: [String: [URL: MusicMetadata]] = [:]
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var operationErrorMessage: String?

    var onStartPlayback: (([QueueTrack], Bool, Int, String) async -> Void)?
    var onTracksDeleted: (([URL]) async -> Void)?
    var onFolderRenamed: ((String, String, [URL: URL]) async -> Void)?

    init(metadataCache: MetadataCache, trackFactory: QueueTrackFactory) {
        self.metadataCache = metadataCache
        self.trackFactory = trackFactory
    }

    private func directoryContents(at directory: URL) throws -> [URL] {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }

        return try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )
    }

    func loadFolders() async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }

        do {
            let contents = try directoryContents(at: trackFactory.musicDirectory)

            let loadedFolders = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                }
                .map(\.lastPathComponent)
                .sorted()

            await MainActor.run {
                folders = loadedFolders
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                folders = []
            }
        }

        await MainActor.run {
            isLoading = false
        }
    }

    func loadTracks(in folder: String) async {
        do {
            let folderURL = trackFactory.musicDirectory.appendingPathComponent(folder, isDirectory: true)
            let contents = try directoryContents(at: folderURL)

            let fileURLs = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
                }
                .filter { SystemTypeResolver.resolve(byPath: $0.path) != nil }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }

            await MainActor.run {
                tracks[folder] = fileURLs
            }

            if !fileURLs.isEmpty {
                var metadata: [URL: MusicMetadata] = [:]
                metadata.reserveCapacity(fileURLs.count)
                await withTaskGroup(of: (URL, MusicMetadata).self) { group in
                    for url in fileURLs {
                        group.addTask {
                            let meta = try? await self.metadataCache.getMetadata(at: url)
                            return (url, meta ?? MusicMetadata(
                                title: url.deletingPathExtension().lastPathComponent,
                                author: nil,
                                game: nil,
                                system: nil,
                                duration: nil
                            ))
                        }
                    }
                    for await (url, meta) in group {
                        metadata[url] = meta
                    }
                }
                let loadedMetadata = metadata
                await MainActor.run {
                    trackMetadata[folder] = loadedMetadata
                }
            } else {
                await MainActor.run {
                    trackMetadata[folder] = [:]
                }
            }
        } catch {
            await MainActor.run {
                tracks[folder] = []
                trackMetadata[folder] = [:]
            }
        }
    }

    func dismissOperationError() {
        operationErrorMessage = nil
    }

    func renameFolder(_ folder: String, to newName: String) async {
        let trimmedName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              trimmedName != ".",
              trimmedName != "..",
              !trimmedName.contains("/"),
              !trimmedName.contains(":")
        else {
            await MainActor.run {
                operationErrorMessage = String(localized: .filebrowserRenameInvalidName)
            }
            return
        }
        guard trimmedName != folder else { return }

        let musicDirectory = trackFactory.musicDirectory
        let sourceURL = musicDirectory.appendingPathComponent(folder, isDirectory: true)
        let destinationURL = musicDirectory.appendingPathComponent(trimmedName, isDirectory: true)
        guard !FileManager.default.fileExists(atPath: destinationURL.path) else {
            await MainActor.run {
                operationErrorMessage = String(localized: .filebrowserRenameFolderExists)
            }
            return
        }

        do {
            let fileURLs = try fileURLs(under: sourceURL)
            let urlMapping = Dictionary(uniqueKeysWithValues: fileURLs.map { oldURL in
                let relativePath = relativePath(of: oldURL, under: sourceURL)
                return (oldURL, destinationURL.appendingPathComponent(relativePath))
            })

            try FileManager.default.moveItem(at: sourceURL, to: destinationURL)
            try await metadataCache.moveMetadata(from: sourceURL, to: destinationURL)

            await MainActor.run {
                if let index = folders.firstIndex(of: folder) {
                    folders[index] = trimmedName
                    folders.sort()
                }
                if let oldTracks = tracks.removeValue(forKey: folder) {
                    tracks[trimmedName] = oldTracks.map { urlMapping[$0] ?? $0 }
                }
                if let oldMetadata = trackMetadata.removeValue(forKey: folder) {
                    var newMetadata: [URL: MusicMetadata] = [:]
                    for (url, metadata) in oldMetadata {
                        newMetadata[urlMapping[url] ?? url] = metadata
                    }
                    trackMetadata[trimmedName] = newMetadata
                }
                operationErrorMessage = nil
            }
            await onFolderRenamed?(folder, trimmedName, urlMapping)
        } catch {
            await MainActor.run {
                operationErrorMessage = error.localizedDescription
            }
        }
    }

    func deleteFolder(_ folder: String) async {
        let folderURL = trackFactory.musicDirectory.appendingPathComponent(folder, isDirectory: true)
        do {
            let deletedURLs = try fileURLs(under: folderURL)
            try await metadataCache.removeMetadata(for: deletedURLs)
            try FileManager.default.removeItem(at: folderURL)

            await MainActor.run {
                folders.removeAll { $0 == folder }
                tracks.removeValue(forKey: folder)
                trackMetadata.removeValue(forKey: folder)
                operationErrorMessage = nil
            }
            await onTracksDeleted?(deletedURLs)
        } catch {
            await MainActor.run {
                operationErrorMessage = error.localizedDescription
            }
        }
    }

    func deleteTrack(_ url: URL, in folder: String) async {
        do {
            try await metadataCache.removeMetadata(for: [url])
            try FileManager.default.removeItem(at: url)

            await MainActor.run {
                tracks[folder]?.removeAll { $0 == url }
                trackMetadata[folder]?[url] = nil
                operationErrorMessage = nil
            }
            await onTracksDeleted?([url])
        } catch {
            await MainActor.run {
                operationErrorMessage = error.localizedDescription
            }
        }
    }

    private func relativePath(of url: URL, under directory: URL) -> String {
        let directoryPath = directory.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        let prefix = directoryPath.hasSuffix("/") ? directoryPath : directoryPath + "/"
        guard path.hasPrefix(prefix) else { return url.lastPathComponent }
        return String(path.dropFirst(prefix.count))
    }

    private func fileURLs(under directory: URL) throws -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var urls: [URL] = []
        for case let url as URL in enumerator {
            let isRegularFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            guard isRegularFile else { continue }
            urls.append(url)
        }
        return urls
    }

    func tracks(for folder: String) -> [URL] {
        tracks[folder] ?? []
    }

    func metadata(for folder: String) -> [URL: MusicMetadata] {
        trackMetadata[folder] ?? [:]
    }

    // MARK: - Playback

    func playAll(in folder: String) async {
        let urls = tracks(for: folder)
        guard !urls.isEmpty else { return }
        await startPlayback(with: urls, shuffle: false, startIndex: 0, folderName: folder)
    }

    func shuffleAll(in folder: String) async {
        let urls = tracks(for: folder)
        guard !urls.isEmpty else { return }
        await startPlayback(with: urls, shuffle: true, startIndex: 0, folderName: folder)
    }

    func play(trackAt url: URL, in folder: String) async {
        let folderURLs = tracks(for: folder)
        guard let startIndex = folderURLs.firstIndex(of: url) else {
            await startPlayback(with: [url], shuffle: false, startIndex: 0, folderName: folder)
            return
        }
        await startPlayback(with: folderURLs, shuffle: false, startIndex: startIndex, folderName: folder)
    }

    private func startPlayback(with urls: [URL], shuffle: Bool, startIndex: Int, folderName: String) async {
        let tracks = await trackFactory.loadTracks(from: urls)
        let orderedTracks = shuffle ? tracks.shuffled() : tracks
        guard !orderedTracks.isEmpty else { return }

        await onStartPlayback?(orderedTracks, shuffle, startIndex, folderName)
    }
}
