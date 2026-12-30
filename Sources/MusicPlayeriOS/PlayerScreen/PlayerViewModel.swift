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

enum TrackTransitionDirection {
    case forward
    case backward
}

@Observable
final class PlayerViewModel {
    private static let secondsInAttosecond = 1e-18
    private static let millisecondsPerSecond = 1000.0
    private static let unknownDurationExtensionMilliseconds = 20000.0
    private static let frequencyPollingInterval: Duration = .milliseconds(16)
    private static let lowPowerFrequencyPollingInterval: Duration = .milliseconds(100)
    private static let slowedFrequencyPollingInterval: Duration = .milliseconds(100)
    private static let defaultPlaybackRate = 1.0
    private static let previousTrackRestartThreshold: TimeInterval = 5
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
    private(set) var playbackRate: Double = PlayerViewModel.defaultPlaybackRate
    private(set) var hasLoadError: Bool = false
    private(set) var frequencyBuckets: [Float32] = .init(repeating: 0, count: 0)
    private(set) var canPlay: Bool = false
    private(set) var currentFolderName: String?
    private(set) var metadataTrackID: URL?
    private(set) var trackTransitionDirection: TrackTransitionDirection = .forward

    private var player: (any MusicPlayer)?
    private var forcesLooping = false
    private var isVisualizationSlowedDown = false
    private var isReducedEnergyModeEnabled = false
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?
    private var optionsTask: Task<Void, Never>?
    private var frequencyTask: Task<Void, Never>?
    private var activeLoadTask: Task<Void, Never>?
    private var indexingUpdatesTask: Task<Void, Never>?
    private var pendingSaveTask: Task<Void, Never>?
    private var didLoadInitial = false
    private let initialSavedState: SavedPlaybackState?

    init(
        trackFactory: QueueTrackFactory,
        stateManager: PlaybackStateManager,
        savedState: SavedPlaybackState? = nil
    ) {
        self.trackFactory = trackFactory
        self.stateManager = stateManager
        initialSavedState = savedState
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
                guard let self else { return }
                await play()
            },
            pause: { [weak self] in
                guard let self else { return }
                await pause()
            },
            togglePlayPause: { [weak self] in
                guard let self else { return }
                await togglePlayPause()
            },
            next: { [weak self] in
                guard let self else { return }
                await next()
            },
            previous: { [weak self] in
                guard let self else { return }
                await previous()
            }
        )

        restoreCachedDisplayState(from: savedState)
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

    func setVisualizationSlowedDown(_ slowedDown: Bool) {
        isVisualizationSlowedDown = slowedDown
    }

    func setReducedEnergyMode(_ enabled: Bool) async {
        isReducedEnergyModeEnabled = enabled
        guard let player else { return }
        await player.setReducedEnergyMode(enabled)
    }

    func startPlayback(
        tracks: [QueueTrack],
        shuffle: Bool,
        startIndex: Int,
        folderName: String
    ) async {
        guard !tracks.isEmpty else { return }

        let isSamePlaylist = currentFolderName == folderName
        let previousTrack = queueViewModel.currentTrack
        let previousTracks = queueViewModel.visibleTracks

        currentFolderName = folderName
        queueViewModel.setInitialTracks(tracks, shuffle: shuffle)
        let index = min(max(startIndex, 0), tracks.count - 1)
        let startTrack = shuffle
            ? (queueViewModel.currentTrack ?? tracks[index])
            : tracks[index]

        if isSamePlaylist,
           let previousTrack,
           let previousIndex = previousTracks.firstIndex(where: { $0.url == previousTrack.url }),
           let selectedIndex = previousTracks.firstIndex(where: { $0.url == startTrack.url })
        {
            trackTransitionDirection = selectedIndex < previousIndex ? .backward : .forward
        } else {
            trackTransitionDirection = .forward
        }

        queueViewModel.currentTrack = startTrack
        saveState()
        await load(track: startTrack)
    }

    func loadInitial() async {
        guard !didLoadInitial else { return }
        didLoadInitial = true

        guard queueViewModel.originalTracks.isEmpty else {
            guard let track = queueViewModel.currentTrack ?? queueViewModel.originalTracks.first else { return }
            queueViewModel.currentTrack = track
            await load(track: track, autoPlay: false)
            return
        }

        let savedState: SavedPlaybackState? = if let initialSavedState {
            initialSavedState
        } else {
            await stateManager.load()
        }
        guard let savedState else { return }

        let folderURL = trackFactory.musicDirectory.appendingPathComponent(savedState.folderName, isDirectory: true)
        guard FileManager.default.fileExists(atPath: folderURL.path) else {
            Self.logger.error("Saved folder no longer exists", metadata: [
                "folder": .string(savedState.folderName),
            ])
            await clearSavedState()
            return
        }

        let savedTrackURL = resolveTrackURL(savedPath: savedState.fileURLPath, folderURL: folderURL)

        do {
            let tracks = try await trackFactory.loadTracks(fromFolderNamed: savedState.folderName)

            currentFolderName = savedState.folderName
            isLooping = savedState.isLooping
            queueViewModel.setInitialTracks(tracks)

            if savedState.isShuffled {
                queueViewModel.restoreShuffledOrder(from: savedState.shuffledURLPaths)
            }

            let restoredTrack: QueueTrack
            if let matchingTrack = queueViewModel.originalTracks
                .first(where: { Self.isSameTrackURL(savedTrackURL, $0.url) })
            {
                restoredTrack = matchingTrack
            } else if let fallbackTrack = queueViewModel.originalTracks.first {
                Self.logger.error("Saved track no longer exists in folder, restoring first track", metadata: [
                    "track": .string(savedState.fileURLPath),
                ])
                restoredTrack = fallbackTrack
            } else {
                await clearSavedState()
                return
            }

            queueViewModel.currentTrack = restoredTrack
            await load(track: restoredTrack, autoPlay: false)
        } catch {
            Self.logger.error("Failed to restore playback state", metadata: [
                "error": .string(error.localizedDescription),
            ])
            await clearSavedState()
        }
    }

    private func resolveTrackURL(savedPath: String, folderURL: URL) -> URL {
        guard savedPath.hasPrefix("/") else {
            return folderURL.appendingPathComponent(savedPath)
        }
        return folderURL.appendingPathComponent(URL(fileURLWithPath: savedPath).lastPathComponent)
    }

    private func restoreCachedDisplayState(from savedState: SavedPlaybackState?) {
        guard let savedState, let cachedMetadata = savedState.metadata else { return }

        let folderURL = trackFactory.musicDirectory.appendingPathComponent(
            savedState.folderName,
            isDirectory: true
        )
        let trackURL = resolveTrackURL(savedPath: savedState.fileURLPath, folderURL: folderURL)
        guard FileManager.default.fileExists(atPath: trackURL.path) else { return }

        currentFolderName = savedState.folderName
        isLooping = savedState.isLooping
        metadata = cachedMetadata
        metadataTrackID = trackURL
        fileName = trackURL.lastPathComponent
        trackName = cachedMetadata.title ?? trackURL.deletingPathExtension().lastPathComponent
        if let duration = cachedMetadata.duration {
            totalSeconds = Double(duration.components.seconds)
                + Double(duration.components.attoseconds) * Self.secondsInAttosecond
        }
        canPlay = true
    }

    private static func isSameTrackURL(_ lhs: URL?, _ rhs: URL) -> Bool {
        guard let lhs else { return false }
        return lhs.standardizedFileURL.resolvingSymlinksInPath().path
            == rhs.standardizedFileURL.resolvingSymlinksInPath().path
    }

    private func saveState() {
        guard let folderName = currentFolderName, let track = queueViewModel.currentTrack else { return }

        let trackPath = track.url.lastPathComponent
        let loopingState = isLooping
        let shuffledState = queueViewModel.isShuffled
        let shuffledPaths: [String] = shuffledState
            ? queueViewModel.shuffledURLPaths.map { URL(fileURLWithPath: $0).lastPathComponent }
            : []
        let cachedMetadata: MusicMetadata? = if Self.isSameTrackURL(metadataTrackID, track.url) {
            metadata
        } else {
            nil
        }
        let previousSaveTask = pendingSaveTask

        pendingSaveTask = Task {
            await previousSaveTask?.value
            await stateManager.save(
                folderName: folderName,
                fileURLPath: trackPath,
                isLooping: loopingState,
                isShuffled: shuffledState,
                shuffledURLPaths: shuffledPaths,
                metadata: cachedMetadata
            )
        }
    }

    private func clearSavedState() async {
        let pendingSaveTask = pendingSaveTask
        self.pendingSaveTask = nil
        await pendingSaveTask?.value
        await stateManager.clear()
        metadata = nil
        metadataTrackID = nil
        trackName = ""
        fileName = ""
        totalSeconds = 0
        canPlay = false
    }

    func next() async {
        guard let track = queueViewModel.nextTrack() else { return }
        trackTransitionDirection = .forward
        queueViewModel.currentTrack = track
        saveState()
        await load(track: track)
    }

    func previous() async {
        if elapsedSeconds > Self.previousTrackRestartThreshold, let player {
            do {
                try await player.restart()
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
            return
        }
        guard let track = queueViewModel.previousTrack() else { return }
        trackTransitionDirection = .backward
        queueViewModel.currentTrack = track
        saveState()
        await load(track: track)
    }

    func selectTrack(_ track: QueueTrack) async {
        if let currentTrack = queueViewModel.currentTrack,
           let currentIndex = queueViewModel.index(of: currentTrack),
           let selectedIndex = queueViewModel.index(of: track)
        {
            trackTransitionDirection = selectedIndex < currentIndex ? .backward : .forward
        } else {
            trackTransitionDirection = .forward
        }
        queueViewModel.currentTrack = track
        saveState()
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
            await clearSavedState()
            return
        }
        trackTransitionDirection = .forward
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
        forcesLooping = false

        playbackState = .paused
        elapsedSeconds = 0
        totalSeconds = 0
        frequencyBuckets = .init(repeating: 0, count: 0)
        metadata = nil
        metadataTrackID = nil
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
        forcesLooping = false

        let url = track.url
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            hasLoadError = true
            error = String(localized: .errorUnsupportedFileFormat)
            NowPlayingInfo.clear()
            metadata = MusicMetadata(
                title: track.title,
                author: String(localized: .metadataUnknown),
                game: String(localized: .metadataUnknown),
                system: String(localized: .metadataUnknown),
                duration: nil
            )
            fileName = url.lastPathComponent
            if !Self.isSameTrackURL(metadataTrackID, url) {
                metadataTrackID = url
            }
            saveState()
            return
        }

        error = nil
        trackName = track.title

        activeLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                try Task.checkCancellation()
                let player = try await MusicPlayerFactory.createMusicPlayer(path: url, format: format)
                try Task.checkCancellation()
                self.player = player

                let loadedMetadata = try await player.metadata
                try Task.checkCancellation()
                metadata = loadedMetadata
                fileName = url.lastPathComponent
                if !Self.isSameTrackURL(metadataTrackID, url) {
                    metadataTrackID = url
                }
                totalSeconds = 0
                if let duration = metadata?.duration {
                    totalSeconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * Self
                        .secondsInAttosecond
                }
                let hasKnownTotalDuration = (loadedMetadata.duration ?? .zero) >= MusicMetadata.minimumKnownDuration
                let forcesLoopingForTrack = !hasKnownTotalDuration
                forcesLooping = forcesLoopingForTrack
                elapsedSeconds = 0

                stateTask = Task { [weak self] in
                    for await state in player.playbackStates {
                        guard let self else { continue }
                        playbackState = state
                        await NowPlayingInfo.updatePlaybackRate(state == .playing ? playbackRate : 0)
                        if state == .ended {
                            await next()
                        }
                    }
                }

                durationTask = Task { [weak self] in
                    for await duration in player.playbackDuration {
                        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) *
                            Self.secondsInAttosecond
                        guard let self else { continue }
                        elapsedSeconds = seconds
                        if !hasKnownTotalDuration {
                            let estimatedTotal = Self.estimatedTotalSeconds(forElapsedSeconds: seconds)
                            totalSeconds = estimatedTotal
                            await NowPlayingInfo.updatePlaybackDuration(estimatedTotal)
                        }
                    }
                }

                optionsTask = Task { [weak self] in
                    for await options in player.options {
                        guard let self, !forcesLoopingForTrack else { continue }
                        isLooping = options.contains(.looping)
                        saveState()
                    }
                }

                frequencyTask = Task { [weak self] in
                    while !Task.isCancelled {
                        let buckets = await player.currentFrequencyBuckets
                        if self?.frequencyBuckets != buckets {
                            self?.frequencyBuckets = buckets
                        }
                        let interval: Duration = if self?.isVisualizationSlowedDown == true {
                            Self.slowedFrequencyPollingInterval
                        } else if ProcessInfo.processInfo.isLowPowerModeEnabled
                            || self?.isReducedEnergyModeEnabled == true
                        {
                            Self.lowPowerFrequencyPollingInterval
                        } else {
                            Self.frequencyPollingInterval
                        }
                        try? await Task.sleep(for: interval)
                    }
                }

                let savedOptions: MusicPlayerOptions = isLooping || forcesLoopingForTrack ? [.looping] : []
                await player.setPlaybackRate(playbackRate)
                await player.setReducedEnergyMode(isReducedEnergyModeEnabled)
                try await player.set(options: savedOptions)
                if autoPlay {
                    try await player.play()
                }

                saveState()
            } catch {
                if Task.isCancelled {
                    return
                }
                hasLoadError = true
                frequencyBuckets = .init(repeating: 0, count: 0)
                NowPlayingInfo.clear()
                metadata = MusicMetadata(
                    title: track.title,
                    author: String(localized: .metadataUnknown),
                    game: String(localized: .metadataUnknown),
                    system: String(localized: .metadataUnknown),
                    duration: nil
                )
                fileName = track.url.lastPathComponent
                if !Self.isSameTrackURL(metadataTrackID, track.url) {
                    metadataTrackID = track.url
                }
                self.error = error.localizedDescription
                saveState()
            }
        }
    }

    private static func estimatedTotalSeconds(forElapsedSeconds elapsedSeconds: TimeInterval) -> TimeInterval {
        let playedMilliseconds = elapsedSeconds * millisecondsPerSecond
        guard playedMilliseconds > 0 else { return 0 }
        return elapsedSeconds * (playedMilliseconds + unknownDurationExtensionMilliseconds) / playedMilliseconds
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
        guard let player else { return }
        let currentState = await player.currentPlaybackState
        if currentState == .playing {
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
        if forcesLooping {
            isLooping.toggle()
            saveState()
            error = nil
            return
        }
        let newOptions: MusicPlayerOptions = isLooping ? [] : [.looping]
        do {
            try await player.set(options: newOptions)
            // isLooping updates via the options stream; saveState will be called from there
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func setPlaybackRate(_ rate: Double) async {
        playbackRate = rate
        guard let player else { return }
        await player.setPlaybackRate(rate)
        if playbackState == .playing {
            await NowPlayingInfo.updatePlaybackRate(rate)
        }
    }

    func dismissError() {
        error = nil
    }
}
