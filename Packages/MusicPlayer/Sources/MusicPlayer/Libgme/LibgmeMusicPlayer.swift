import Foundation

final class LibgmeMusicPlayer: MusicPlayer, Sendable {

    private static let sampleRate: Int32 = 44_100

    private let playbackController: LibgmePlaybackController
    private let decoder: LibgmeDecoder

    init(path: URL, format: LibgmeMusicFormat) throws {
        let libgmeType = LibgmeMusicType(format: format)

        self.decoder = try LibgmeDecoder(
            path: path,
            type: libgmeType,
            sampleRate: LibgmeMusicPlayer.sampleRate
        )
        self.playbackController = try LibgmePlaybackController(
            decoder: self.decoder,
            audioOutput: LibgmeAudioOutput(decoder: self.decoder)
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
