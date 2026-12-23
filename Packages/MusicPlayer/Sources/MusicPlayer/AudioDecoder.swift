import AVFoundation
import Core

protocol AudioDecoder: AnyObject, Sendable {
    var path: URL { get }
    var metadata: MusicMetadata { get }
    var sampleRate: Int32 { get }

    func render(into buffer: UnsafeMutablePointer<Int16>, sampleCount: Int32) throws
    func set(options: MusicPlayerOptions) throws
    func requestRestart() throws
    func hasReachedEnd() -> Bool
    func currentPlaybackDuration() -> Duration
}
