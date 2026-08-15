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

    var onStartPlayback: (([QueueTrack], Bool, Int) async -> Void)?

    init(metadataCache: MetadataCache, trackFactory: QueueTrackFactory) {
        self.metadataCache = metadataCache
        self.trackFactory = trackFactory
    }

    func loadFolders() async {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }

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
                                duration: nil
                            ))
                        }
                    }
                    for await (url, meta) in group {
                        metadata[url] = meta
                    }
                }
                await MainActor.run {
                    trackMetadata[folder] = metadata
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

    func tracks(for folder: String) -> [URL] {
        tracks[folder] ?? []
    }

    func metadata(for folder: String) -> [URL: MusicMetadata] {
        trackMetadata[folder] ?? [:]
    }

    // MARK: - Playback

    // TODOWDB: GENERATED: playAll
    func playAll(in folder: String) async {
        let urls = tracks(for: folder)
        guard !urls.isEmpty else { return }
        await startPlayback(with: urls, shuffle: false, startIndex: 0)
    }

    // TODOWDB: GENERATED: shuffleAll
    func shuffleAll(in folder: String) async {
        let urls = tracks(for: folder)
        guard !urls.isEmpty else { return }
        await startPlayback(with: urls, shuffle: true, startIndex: 0)
    }

    // TODOWDB: GENERATED: play single track
    func play(trackAt url: URL, in folder: String) async {
        let folderURLs = tracks(for: folder)
        guard let startIndex = folderURLs.firstIndex(of: url) else {
            await startPlayback(with: [url], shuffle: false, startIndex: 0)
            return
        }
        await startPlayback(with: folderURLs, shuffle: false, startIndex: startIndex)
    }

    // TODOWDB: GENERATED: startPlayback
    private func startPlayback(with urls: [URL], shuffle: Bool, startIndex: Int) async {
        let tracks = await trackFactory.loadTracks(from: urls)
        let orderedTracks = shuffle ? tracks.shuffled() : tracks
        guard !orderedTracks.isEmpty else { return }

        await onStartPlayback?(orderedTracks, shuffle, startIndex)
    }
}
