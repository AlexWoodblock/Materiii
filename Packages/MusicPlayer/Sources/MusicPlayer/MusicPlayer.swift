import Foundation

public protocol MusicPlayer: Sendable {
    var playbackStates: AsyncStream<MusicPlaybackState> { get }
    var playbackDuration: AsyncStream<Duration> { get }
    var options: AsyncStream<MusicPlayerOptions> { get }

    var currentPlaybackState: MusicPlaybackState { get async }
    var currentDuration: Duration { get async }
    
    var metadata: MusicMetadata { get async throws }
    
    var currentOptions: MusicPlayerOptions { get async }
    
    var currentFrequencyBuckets: [Float32] { get async }

    func play() async throws
    func pause() async

    func set(options: MusicPlayerOptions) async throws
}

public struct MusicPlayerOptions: OptionSet, Sendable {
    public let rawValue: Int
    
    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let looping = MusicPlayerOptions(rawValue: 1 << 0)
}

public struct MusicMetadata: Sendable {
    public let title: String?
    public let author: String?
    public let game: String?
    public let duration: Duration?

    public init(title: String?, author: String?, game: String?, duration: Duration?) {
        self.title = title
        self.author = author
        self.game = game
        self.duration = duration
    }
}

public enum MusicPlaybackState: Sendable {
    case paused
    case playing
    case ended
}
