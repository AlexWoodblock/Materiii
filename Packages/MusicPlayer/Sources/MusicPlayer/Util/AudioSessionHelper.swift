import AVFoundation
import Core

#if os(iOS) || os(tvOS)
import MediaPlayer
#endif

public enum NowPlayingInfo {
    public static func clear() {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        Task { @MainActor in
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
        #endif
    }

    public static func configureRemoteCommands(
        play: (@MainActor @Sendable () -> Void)? = nil,
        pause: (@MainActor @Sendable () -> Void)? = nil,
        next: (@MainActor @Sendable () -> Void)? = nil,
        previous: (@MainActor @Sendable () -> Void)? = nil
    ) {
        AudioSessionHelper.setupRemoteCommands(
            play: play,
            pause: pause,
            nextTrack: next,
            previousTrack: previous
        )
    }
}

enum AudioSessionHelper {
    static func activatePlaybackSession() throws {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        #endif
    }

    static func publish(metadata: MusicMetadata) {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        Task { @MainActor in
            var nowPlayingInfo = [String: Any]()

            if let title = metadata.title {
                nowPlayingInfo[MPMediaItemPropertyTitle] = title
            }
            if let author = metadata.author {
                nowPlayingInfo[MPMediaItemPropertyArtist] = author
            }
            if let game = metadata.game {
                nowPlayingInfo[MPMediaItemPropertyAlbumTitle] = game
            }
            if let duration = metadata.duration {
                let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * 1e-18
                nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = seconds
            }

            nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = 1.0

            MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        }
        #endif
    }

    static func updateElapsedTime(_ duration: Duration) {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        Task { @MainActor in
            let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * 1e-18
            var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
            nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = seconds
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        }
        #endif
    }

    static func setupRemoteCommands(
        play: (@MainActor @Sendable () -> Void)? = nil,
        pause: (@MainActor @Sendable () -> Void)? = nil,
        nextTrack: (@MainActor @Sendable () -> Void)? = nil,
        previousTrack: (@MainActor @Sendable () -> Void)? = nil
    ) {
        #if os(iOS) || os(tvOS)
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.nextTrackCommand.removeTarget(nil)
        center.previousTrackCommand.removeTarget(nil)

        if let play {
            center.playCommand.isEnabled = true
            center.playCommand.addTarget { _ in
                Task {
                    await play()
                }
                return .success
            }
        } else {
            center.playCommand.isEnabled = false
        }

        if let pause {
            center.pauseCommand.isEnabled = true
            center.pauseCommand.addTarget { _ in
                Task {
                    await pause()
                }
                return .success
            }
        } else {
            center.pauseCommand.isEnabled = false
        }

        if let nextTrack {
            center.nextTrackCommand.isEnabled = true
            center.nextTrackCommand.addTarget { _ in
                Task {
                    await nextTrack()
                }
                return .success
            }
        } else {
            center.nextTrackCommand.isEnabled = false
        }

        if let previousTrack {
            center.previousTrackCommand.isEnabled = true
            center.previousTrackCommand.addTarget { _ in
                Task {
                    await previousTrack()
                }
                return .success
            }
        } else {
            center.previousTrackCommand.isEnabled = false
        }
        #endif
    }
}
