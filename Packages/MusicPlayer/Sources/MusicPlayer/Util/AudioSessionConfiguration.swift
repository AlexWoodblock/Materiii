import AVFoundation

// TODOWDB: publish data about currently played track!
enum AudioSessionHelper {
    static func activatePlaybackSession() throws {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        #endif
    }
}
