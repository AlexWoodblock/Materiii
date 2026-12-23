import Core
import Foundation
import Logging
import MetadataDB
import MusicPlayer
import Observation

private struct BundledTrack {
    let name: String
    let fileExtension: String
}

@Observable
final class PlayerViewModel {
    private static let secondsInAttosecond = 1e-18
    private static let frequencyPollingInterval: Duration = .milliseconds(16)
    private static let logger = Logger(label: "PlayerViewModel")

    let trackFactory: QueueTrackFactory
    let stateManager: PlaybackStateManager

    let queueViewModel: QueueViewModel

    private(set) var metadata: MusicMetadata?
    private(set) var playbackState: MusicPlaybackState = .paused
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var totalSeconds: TimeInterval = 0
    private(set) var error: String?
    private(set) var trackName: String = ""
    private(set) var fileName: String = ""
    private(set) var isLooping: Bool = true
    private(set) var hasLoadError: Bool = false
    private(set) var frequencyBuckets: [Float32] = .init(repeating: 0, count: 0)
    private(set) var canPlay: Bool = false
    private(set) var currentFolderName: String?

    private var player: (any MusicPlayer)?
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?
    private var optionsTask: Task<Void, Never>?
    private var frequencyTask: Task<Void, Never>?
    private var activeLoadTask: Task<Void, Never>?
    private var indexingUpdatesTask: Task<Void, Never>?

    init(trackFactory: QueueTrackFactory, stateManager: PlaybackStateManager) {
        self.trackFactory = trackFactory
        self.stateManager = stateManager
        queueViewModel = QueueViewModel()
        queueViewModel.onStateChange = { [weak self] in
            self?.saveState()
        }

        let indexingUpdates = trackFactory.metadataCache.indexingUpdates
        indexingUpdatesTask = Task { [weak self] in
            for await _ in indexingUpdates {
                await self?.refreshQueueMetadata()
            }
        }

        NowPlayingInfo.configureRemoteCommands(
            play: { [weak self] in
                Task { await self?.play() }
            },
            pause: { [weak self] in
                Task { await self?.pause() }
            },
            next: { [weak self] in
                Task { await self?.next() }
            },
            previous: { [weak self] in
                Task { await self?.previous() }
            }
        )
    }

    deinit {
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()
        activeLoadTask?.cancel()
        indexingUpdatesTask?.cancel()
    }

    private func refreshQueueMetadata() async {
        let urls = queueViewModel.originalTracks.map(\.url)
        guard !urls.isEmpty else { return }
        let tracks = await trackFactory.loadTracks(from: urls)
        queueViewModel.updateTrackMetadata(tracks)
    }

    func setCurrentFolder(_ folderName: String) {
        currentFolderName = folderName
    }

    func loadInitial() async {
        guard queueViewModel.originalTracks.isEmpty else {
            guard let track = queueViewModel.originalTracks.first else { return }
            queueViewModel.currentTrack = track
            await load(track: track, autoPlay: false)
            return
        }

        let savedState = await stateManager.load()
        guard let savedState else { return }

        let folderURL = trackFactory.musicDirectory.appendingPathComponent(savedState.folderName, isDirectory: true)
        guard FileManager.default.fileExists(atPath: folderURL.path) else {
            Self.logger.error("Saved folder no longer exists", metadata: [
                "folder": .string(savedState.folderName),
            ])
            await stateManager.clear()
            return
        }

        let fileURL = URL(fileURLWithPath: savedState.fileURLPath)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            Self.logger.error("Saved file no longer exists", metadata: [
                "file": .string(savedState.fileURLPath),
            ])
            await stateManager.clear()
            return
        }

        do {
            let tracks = try await trackFactory.loadTracks(fromFolderNamed: savedState.folderName)

            if savedState.isShuffled {
                let savedPaths = Set(savedState.shuffledURLPaths)
                let folderPaths = Set(tracks.map(\.url.path))
                guard savedPaths == folderPaths else {
                    Self.logger.error("Shuffle order mismatch: folder files changed since last save")
                    await stateManager.clear()
                    return
                }
            }

            currentFolderName = savedState.folderName
            queueViewModel.setInitialTracks(tracks)

            if savedState.isShuffled {
                queueViewModel.restoreShuffledOrder(from: savedState.shuffledURLPaths)
            }

            guard let restoredTrack = queueViewModel.originalTracks
                .first(where: { $0.url.path == savedState.fileURLPath })
            else {
                Self.logger.error("Saved track not found in folder tracks")
                await stateManager.clear()
                return
            }

            queueViewModel.currentTrack = restoredTrack

            if savedState.isLooping {
                isLooping = true
            }

            await load(track: restoredTrack, autoPlay: false)
        } catch {
            Self.logger.error("Failed to restore playback state", metadata: [
                "error": .string(error.localizedDescription),
            ])
            await stateManager.clear()
        }
    }

    private func saveState() {
        guard let folderName = currentFolderName, let track = queueViewModel.currentTrack else { return }

        let shuffledPaths: [String] = if queueViewModel.isShuffled {
            queueViewModel.shuffledURLPaths
        } else {
            []
        }

        Task {
            await stateManager.save(
                folderName: folderName,
                fileURLPath: track.url.path,
                isLooping: isLooping,
                isShuffled: queueViewModel.isShuffled,
                shuffledURLPaths: shuffledPaths
            )
        }
    }

    func next() async {
        guard let track = queueViewModel.nextTrack() else { return }
        queueViewModel.currentTrack = track
        await load(track: track)
    }

    func previous() async {
        guard let track = queueViewModel.previousTrack() else { return }
        queueViewModel.currentTrack = track
        await load(track: track)
    }

    func selectTrack(_ track: QueueTrack) async {
        queueViewModel.currentTrack = track
        await load(track: track)
    }

    func renameFolder(from oldName: String, to newName: String, urlMapping: [URL: URL]) async {
        if currentFolderName == oldName {
            currentFolderName = newName
        }
        queueViewModel.moveTracks(urlMapping: urlMapping)
    }

    func removeTracks(_ urls: [URL]) async {
        let wasCurrentRemoved = queueViewModel.removeTracks(with: urls)
        guard wasCurrentRemoved else { return }

        await stopPlayback()

        guard let nextTrack = queueViewModel.currentTrack else {
            currentFolderName = nil
            await stateManager.clear()
            return
        }
        await load(track: nextTrack, autoPlay: false)
    }

    private func stopPlayback() async {
        activeLoadTask?.cancel()
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()

        if let player {
            await player.pause()
        }
        player = nil

        playbackState = .paused
        elapsedSeconds = 0
        totalSeconds = 0
        frequencyBuckets = .init(repeating: 0, count: 0)
        metadata = nil
        trackName = ""
        fileName = ""
        error = nil
        hasLoadError = false
        canPlay = false
        NowPlayingInfo.clear()
    }

    private func load(track: QueueTrack, autoPlay: Bool = true) async {
        canPlay = true
        hasLoadError = false
        error = nil
        activeLoadTask?.cancel()
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()
        player = nil

        let url = track.url
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            hasLoadError = true
            error = String(localized: .errorUnsupportedFileFormat)
            NowPlayingInfo.clear()
            metadata = MusicMetadata(
                title: track.title,
                author: String(localized: .metadataUnknown),
                game: String(localized: .metadataUnknown),
                duration: nil
            )
            return
        }

        error = nil
        trackName = track.title
        fileName = track.url.lastPathComponent

        activeLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let player = try await MusicPlayerFactory().createMusicPlayer(path: url, format: format)
                self.player = player

                metadata = try await player.metadata
                totalSeconds = 0
                if let duration = metadata?.duration {
                    totalSeconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * Self
                        .secondsInAttosecond
                }
                elapsedSeconds = 0

                stateTask = Task { [weak self] in
                    for await state in player.playbackStates {
                        self?.playbackState = state
                    }
                }

                durationTask = Task { [weak self] in
                    for await duration in player.playbackDuration {
                        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) *
                            Self.secondsInAttosecond
                        self?.elapsedSeconds = seconds
                    }
                }

                let initialOptions = await player.currentOptions
                isLooping = initialOptions.contains(.looping)

                optionsTask = Task { [weak self] in
                    for await options in player.options {
                        self?.isLooping = options.contains(.looping)
                        self?.saveState()
                    }
                }

                frequencyTask = Task { [weak self] in
                    while !Task.isCancelled {
                        let buckets = await player.currentFrequencyBuckets
                        self?.frequencyBuckets = buckets
                        try? await Task.sleep(for: Self.frequencyPollingInterval)
                    }
                }

                let savedOptions: MusicPlayerOptions = isLooping ? [.looping] : []
                try await player.set(options: savedOptions)
                if autoPlay {
                    try await player.play()
                }

                saveState()
            } catch {
                hasLoadError = true
                frequencyBuckets = .init(repeating: 0, count: 0)
                NowPlayingInfo.clear()
                metadata = MusicMetadata(
                    title: track.title,
                    author: String(localized: .metadataUnknown),
                    game: String(localized: .metadataUnknown),
                    duration: nil
                )
                self.error = error.localizedDescription
            }
        }
    }

    func play() async {
        guard let player else { return }
        do {
            try await player.play()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func pause() async {
        guard let player else { return }
        await player.pause()
        error = nil
    }

    func togglePlayPause() async {
        if playbackState == .playing {
            await pause()
        } else {
            await play()
        }
    }

    func toggleShuffle() {
        queueViewModel.toggleShuffle()
    }

    func toggleLooping() async {
        guard let player else { return }
        let newOptions: MusicPlayerOptions = isLooping ? [] : [.looping]
        do {
            try await player.set(options: newOptions)
            // isLooping updates via the options stream; saveState will be called from there
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func dismissError() {
        error = nil
    }
}
