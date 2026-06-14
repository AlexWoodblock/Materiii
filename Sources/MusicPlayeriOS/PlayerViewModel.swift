import Foundation
import MusicPlayer
import Core
import Observation

@Observable
final class PlayerViewModel {
    private(set) var metadata: MusicMetadata?
    private(set) var playbackState: MusicPlaybackState = .paused
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var totalSeconds: TimeInterval = 0
    private(set) var error: String?

    private var player: (any MusicPlayer)?
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?

    deinit {
        stateTask?.cancel()
        durationTask?.cancel()
    }

    func load() async throws {
        guard let url = Bundle.main.url(forResource: "sonic", withExtension: "vgm") else {
            error = "Bundled audio file not found"
            return
        }

        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            error = "Unsupported file format"
            return
        }

        let player = try await MusicPlayerFactory().createMusicPlayer(path: url, format: format)
        self.player = player

        metadata = try await player.getMetadata()
        if let duration = metadata?.duration {
            totalSeconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        }

        stateTask = Task { [weak self] in
            for await state in player.playbackStates {
                self?.playbackState = state
            }
        }

        durationTask = Task { [weak self] in
            for await duration in player.playbackDuration {
                let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
                self?.elapsedSeconds = seconds
            }
        }

        try player.set(options: [])
        try await player.play()
    }

    func togglePlayPause() async {
        guard let player else { return }
        if playbackState == .playing {
            await player.pause()
        } else {
            try? await player.play()
        }
    }
}