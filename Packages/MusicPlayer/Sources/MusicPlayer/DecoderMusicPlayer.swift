import Core
import Foundation

final class DecoderMusicPlayer: MusicPlayer, Sendable {
    private let playbackController: PlaybackController
    private let decoder: any AudioDecoder

    init(decoder: any AudioDecoder) {
        self.decoder = decoder
        let accumulator = AudioSampleAccumulator(capacity: 8192)
        guard let audioOutput = try? AudioOutput(decoder: decoder, accumulator: accumulator) else {
            fatalError("Failed to create AudioOutput")
        }
        let analyzer = AudioAnalyzer()
        playbackController = PlaybackController(
            decoder: decoder,
            audioOutput: audioOutput,
            analyzer: analyzer,
            accumulator: accumulator
        )
    }

    var currentPlaybackState: MusicPlaybackState {
        get async {
            await playbackController.currentPlaybackState
        }
    }

    var currentDuration: Duration {
        get async {
            await playbackController.currentDuration
        }
    }

    var playbackStates: AsyncStream<MusicPlaybackState> {
        playbackController.playbackStates
    }

    var metadata: MusicMetadata {
        get async {
            decoder.metadata
        }
    }

    var options: AsyncStream<MusicPlayerOptions> {
        playbackController.optionsUpdates
    }

    var currentOptions: MusicPlayerOptions {
        get async {
            await playbackController.options
        }
    }

    var playbackDuration: AsyncStream<Duration> {
        playbackController.playbackDuration
    }

    var currentFrequencyBuckets: [Float32] {
        get async {
            await playbackController.readBuckets()
        }
    }

    func play() async throws {
        try await playbackController.play()
    }

    func pause() async {
        await playbackController.pause()
    }

    func restart() async throws {
        try await playbackController.restart()
    }

    func set(options: MusicPlayerOptions) async throws {
        try await playbackController.set(options: options)
    }

    func setPlaybackRate(_ rate: Double) async {
        await playbackController.setPlaybackRate(rate)
    }

    func setReducedEnergyMode(_ enabled: Bool) async {
        await playbackController.setReducedEnergyMode(enabled)
    }
}
