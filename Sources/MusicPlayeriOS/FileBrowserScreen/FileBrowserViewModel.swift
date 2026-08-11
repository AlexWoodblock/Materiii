import Core
import Foundation
import MetadataDB
import Observation

// TODOWDB: add search
@Observable
final class FileBrowserViewModel {
    let playerViewModel: PlayerViewModel
    private let metadataCache: MetadataCache
    private(set) var folders: [String] = []
    private(set) var tracks: [String: [URL]] = [:]
    private(set) var trackMetadata: [String: [URL: MusicMetadata]] = [:]
    private(set) var subfolders: [String: [String]] = [:]
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    init(playerViewModel: PlayerViewModel, metadataCache: MetadataCache) {
        self.playerViewModel = playerViewModel
        self.metadataCache = metadataCache
    }

    func loadFolders() async {
        isLoading = true
        errorMessage = nil

        do {
            let musicDir = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: false
            )
            .appendingPathComponent("Music", isDirectory: true)

            let contents = try FileManager.default.contentsOfDirectory(
                at: musicDir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            folders = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                }
                .map(\.lastPathComponent)
                .sorted()
        } catch {
            errorMessage = error.localizedDescription
            folders = []
        }

        isLoading = false
    }

    func loadTracks(in folder: String) async {
        do {
            let folderURL = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: false
            )
            .appendingPathComponent("Music/\(folder)", isDirectory: true)

            let contents = try FileManager.default.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )

            let fileURLs = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
                }
                .filter { SystemTypeResolver.isSupportFile(byPath: $0.path) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }

            tracks[folder] = fileURLs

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
                                duration: nil
                            ))
                        }
                    }
                    for await (url, meta) in group {
                        metadata[url] = meta
                    }
                }
                trackMetadata[folder] = metadata
            } else {
                trackMetadata[folder] = [:]
            }
        } catch {
            tracks[folder] = []
            trackMetadata[folder] = [:]
        }
    }

    func tracks(for folder: String) -> [URL] {
        tracks[folder] ?? []
    }

    func metadata(for folder: String) -> [URL: MusicMetadata] {
        trackMetadata[folder] ?? [:]
    }

    func loadSubfolders(in folder: String) async {
        do {
            let folderURL = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: false
            )
            .appendingPathComponent("Music/\(folder)", isDirectory: true)

            let contents = try FileManager.default.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            let subfolderNames = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                }
                .map(\.lastPathComponent)
                .sorted()

            subfolders[folder] = subfolderNames
        } catch {
            subfolders[folder] = []
        }
    }

    func subfolders(for folder: String) -> [String] {
        subfolders[folder] ?? []
    }
}
