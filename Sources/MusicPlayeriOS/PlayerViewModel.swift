import Foundation
import MusicPlayer
import Core
import Observation

private struct BundledTrack {
    let name: String
    let fileExtension: String
}

private let tracks: [BundledTrack] = [
    .init(name: "sonic", fileExtension: "vgm"),
    .init(name: "ff6", fileExtension: "spc"),
    .init(name: "broken2", fileExtension: "nsf"),
]

@Observable
final class PlayerViewModel {
    private(set) var metadata: MusicMetadata?
    private(set) var playbackState: MusicPlaybackState = .paused
    private(set) var elapsedSeconds: TimeInterval = 0
    private(set) var totalSeconds: TimeInterval = 0
    private(set) var error: String?
    private(set) var trackName: String = ""

    private var player: (any MusicPlayer)?
    private var stateTask: Task<Void, Never>?
    private var durationTask: Task<Void, Never>?
    private var activeLoadTask: Task<Void, Never>?

    deinit {
        stateTask?.cancel()
        durationTask?.cancel()
        activeLoadTask?.cancel()
    }

    func loadInitial() async {
        await load(at: 0)
    }

    func next() async {
        guard let current = tracks.firstIndex(where: { "\($0.name).\($0.fileExtension)" == trackName }) else {
            await load(at: 0)
            return
        }
        await load(at: (current + 1) % tracks.count)
    }

    func previous() async {
        guard let current = tracks.firstIndex(where: { "\($0.name).\($0.fileExtension)" == trackName }) else {
            await load(at: 0)
            return
        }
        await load(at: (current - 1 + tracks.count) % tracks.count)
    }

    private func load(at index: Int) async {
        activeLoadTask?.cancel()
        stateTask?.cancel()
        durationTask?.cancel()
        player = nil

        let track = tracks[index]
        guard let url = Bundle.main.url(forResource: track.name, withExtension: track.fileExtension) else {
            error = "Bundled audio file \(track.name).\(track.fileExtension) not found"
            return
        }
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            error = "Unsupported file format"
            return
        }

        error = nil
        trackName = "\(track.name).\(track.fileExtension)"

        let loadTask = Task {
            let player = try await MusicPlayerFactory().createMusicPlayer(path: url, format: format)
            return player
        }
        activeLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let player = try await loadTask.value
                self.player = player

                metadata = try await player.metadata
                if let duration = metadata?.duration {
                    totalSeconds = Double(duration.components.seconds)
                }
                elapsedSeconds = 0

                stateTask = Task { [weak self] in
                    for await state in player.playbackStates {
                        self?.playbackState = state
                    }
                }
                durationTask = Task { [weak self] in
                    for await duration in player.playbackDuration {
                        let seconds = Double(duration.components.seconds)
                        self?.elapsedSeconds = seconds
                    }
                }

                try await player.set(options: [])
                try await player.play()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func dismissError() {
        error = nil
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
}