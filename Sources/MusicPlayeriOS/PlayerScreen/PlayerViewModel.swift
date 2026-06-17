import Foundation
import MusicPlayer
import Core
import Observation

private struct BundledTrack {
    let name: String
    let fileExtension: String
}

// TODOWDB: add actual queue
private let tracks: [BundledTrack] = [
    .init(name: "ff6", fileExtension: "spc"),
    .init(name: "sonic", fileExtension: "vgm"),
    .init(name: "ff7", fileExtension: "minipsf"),
    .init(name: "broken2", fileExtension: "nsf"),
]

@Observable
final class PlayerViewModel {

    private static let secondsInAttosecond = 1e-18
    private static let loopingUserDefaultsKey = "isLooping"
    private static let frequencyPollingInterval: Duration = .milliseconds(16)

    private let userDefaults: UserDefaults

    private(set) var metadata: MusicMetadata?
    private(set) var playbackState: MusicPlaybackState = .paused
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var totalSeconds: TimeInterval = 0
    private(set) var error: String?
    private(set) var trackName: String = ""
    private(set) var isLooping: Bool
    private(set) var hasLoadError: Bool = false
    private(set) var frequencyBuckets: [Float32] = .init(repeating: 0, count: 0)

    private var trackIndex = 0
    private var player: (any MusicPlayer)?
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?
    private var optionsTask: Task<Void, Never>?
    private var frequencyTask: Task<Void, Never>?
    private var activeLoadTask: Task<Void, Never>?

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        isLooping = userDefaults.bool(forKey: Self.loopingUserDefaultsKey)
    }

    deinit {
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()
        activeLoadTask?.cancel()
    }

    func loadInitial() async {
        await load(at: 0)
    }

    func next() async {
        trackIndex = (trackIndex + 1) % tracks.count
        await load(at: trackIndex)
    }

    func previous() async {
        trackIndex = (trackIndex - 1 + tracks.count) % tracks.count
        await load(at: trackIndex)
    }


    private func load(at index: Int) async {
        hasLoadError = false
        error = nil
        activeLoadTask?.cancel()
        stateTask?.cancel()
        durationTask?.cancel()
        optionsTask?.cancel()
        frequencyTask?.cancel()
        player = nil

        let track = tracks[index]
        guard let url = Bundle.main.url(forResource: track.name, withExtension: track.fileExtension) else {
            hasLoadError = true
            error = "Bundled audio file \(track.name).\(track.fileExtension) not found"
            return
        }
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            hasLoadError = true
            error = "Unsupported file format"
            return
        }

        error = nil
        trackName = "\(track.name).\(track.fileExtension)"

        activeLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let player = try await MusicPlayerFactory().createMusicPlayer(path: url, format: format)
                self.player = player

                metadata = try await player.metadata
                if let duration = metadata?.duration {
                    totalSeconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * Self.secondsInAttosecond
                }
                elapsedSeconds = 0

                stateTask = Task { [weak self] in
                    for await state in player.playbackStates {
                        self?.playbackState = state
                    }
                }

                durationTask = Task { [weak self] in
                    for await duration in player.playbackDuration {
                        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * Self.secondsInAttosecond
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
                    // TODOWDB: set to 0 once the song has ended, and also stop polling once song is paused or stopped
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
