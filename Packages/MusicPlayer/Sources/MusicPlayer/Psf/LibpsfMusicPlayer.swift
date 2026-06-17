import Foundation

final class LibpsfMusicPlayer: MusicPlayer, Sendable {

    private static let sampleRate: Int32 = 44_100

    private let playbackController: LibpsfPlaybackController
    private let decoder: LibpsfDecoder

    init(path: URL) throws {
        self.decoder = try LibpsfDecoder(path: path)
        let accumulator = AudioSampleAccumulator(capacity: 8192)
        let audioOutput = try LibpsfAudioOutput(
            decoder: self.decoder,
            accumulator: accumulator
        )
        let analyzer = AudioAnalyzer()
        self.playbackController = LibpsfPlaybackController(
            decoder: self.decoder,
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

    func set(options: MusicPlayerOptions) async throws {
        try await playbackController.set(options: options)
    }
}