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

// TODOWDB: fix the time track for looping tracks going into infinity
@Observable
final class PlayerViewModel {
    private static let secondsInAttosecond = 1e-18
    private static let loopingUserDefaultsKey = "isLooping"
    private static let frequencyPollingInterval: Duration = .milliseconds(16)
    private static let logger = Logger(label: "PlayerViewModel")

    private let userDefaults: UserDefaults
    let trackFactory: QueueTrackFactory

    let queueViewModel: QueueViewModel

    private(set) var metadata: MusicMetadata?
    private(set) var playbackState: MusicPlaybackState = .paused
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var totalSeconds: TimeInterval = 0
    private(set) var error: String?
    private(set) var trackName: String = ""
    private(set) var fileName: String = ""
    private(set) var isLooping: Bool
    private(set) var hasLoadError: Bool = false
    private(set) var frequencyBuckets: [Float32] = .init(repeating: 0, count: 0)
    private(set) var canPlay: Bool = false

    private var player: (any MusicPlayer)?
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?
    private var optionsTask: Task<Void, Never>?
    private var frequencyTask: Task<Void, Never>?
    private var activeLoadTask: Task<Void, Never>?

    init(userDefaults: UserDefaults = .standard, trackFactory: QueueTrackFactory) {
        self.userDefaults = userDefaults
        self.trackFactory = trackFactory
        isLooping = userDefaults.bool(forKey: Self.loopingUserDefaultsKey)

        queueViewModel = QueueViewModel()
    }

    deinit {
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()
        activeLoadTask?.cancel()
    }

    func loadInitial() async {
        guard queueViewModel.originalTracks.isEmpty else {
            guard let track = queueViewModel.originalTracks.first else { return }
            queueViewModel.currentTrack = track
            await load(track: track)
            return
        }

        // TODOWDB: read latest state from disk (track / folder), and try to replay from there, and fall back to not playing state if it fails

        // TODOWDB: remove
        var tracks: [QueueTrack]
        do {
            tracks = try await trackFactory.loadTracks(fromFolderNamed: "test_import")
        } catch {
            Self.logger.debug("Failed to load tracks from test_import: \(error)")
            return
        }

        guard let firstTrack = tracks.first else { return }

        queueViewModel.setInitialTracks(tracks)
        await load(track: firstTrack)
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

    private func load(track: QueueTrack) async {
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
            error = String(localized: "error.unsupportedFileFormat")
            metadata = MusicMetadata(
                title: track.title,
                author: String(localized: "metadata.unknown"),
                game: String(localized: "metadata.unknown"),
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
                try await player.play()
            } catch {
                hasLoadError = true
                frequencyBuckets = .init(repeating: 0, count: 0)
                metadata = MusicMetadata(
                    title: track.title,
                    author: String(localized: "metadata.unknown"),
                    game: String(localized: "metadata.unknown"),
                    duration: nil
                )
                self.error = error.localizedDescription
            }
        }
    }

    func togglePlayPause() async {
        guard let player else { return }
        do {
            if playbackState == .playing {
                await player.pause()
            } else {
                try await player.play()
            }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func toggleLooping() async {
        guard let player else { return }
        let newOptions: MusicPlayerOptions = isLooping ? [] : [.looping]
        do {
            try await player.set(options: newOptions)
            userDefaults.set(!isLooping, forKey: Self.loopingUserDefaultsKey)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    func dismissError() {
        error = nil
    }
}
