import AVFoundation
import Core
import Dispatch

#if canImport(UIKit)
import UIKit
#endif
#if os(iOS) || os(tvOS)
import MediaPlayer
#endif

public enum NowPlayingInfo {
    public static func clear() {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        Task { @MainActor in
            AudioSessionHelper.clear()
        }
        #endif
    }

    public static func configureRemoteCommands(
        play: (@Sendable () async -> Void)? = nil,
        pause: (@Sendable () async -> Void)? = nil,
        togglePlayPause: (@Sendable () async -> Void)? = nil,
        next: (@Sendable () async -> Void)? = nil,
        previous: (@Sendable () async -> Void)? = nil
    ) {
        AudioSessionHelper.setupRemoteCommands(
            play: play,
            pause: pause,
            togglePlayPause: togglePlayPause,
            nextTrack: next,
            previousTrack: previous
        )
    }

    public static func updatePlaybackRate(_ rate: Double) async {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        await AudioSessionHelper.updatePlaybackRate(rate)
        #endif
    }

    public static func updatePlaybackDuration(_ seconds: Double) async {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        await AudioSessionHelper.updatePlaybackDuration(seconds)
        #endif
    }
}

@MainActor
enum AudioSessionHelper {
    private static var currentPlaybackRate: Double = 1
    nonisolated static func activatePlaybackSession() throws {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        #endif
    }

    static func clear() {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        currentPlaybackRate = 1
        #endif
    }

    static func publish(metadata: MusicMetadata, fileExtension: String) async {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        let artworkData = await NowPlayingArtworkProvider.shared.artworkData(
            system: metadata.system,
            forExtension: fileExtension
        )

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
        if let duration = metadata.duration, duration >= MusicMetadata.minimumKnownDuration {
            let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * 1e-18
            nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = seconds
        }
        if let artworkData, let artworkImage = UIImage(data: artworkData) {
            nowPlayingInfo[MPMediaItemPropertyArtwork] = makeArtwork(from: artworkImage)
        }

        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = currentPlaybackRate
        nowPlayingInfo[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        #endif
    }

    private nonisolated static func makeArtwork(from image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in
            image
        }
    }

    static func updatePlaybackRate(_ rate: Double) {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        currentPlaybackRate = rate
        var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = rate
        nowPlayingInfo[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        #endif
    }

    static func updateElapsedTime(_ duration: Duration) {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) * 1e-18
        var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = seconds
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        #endif
    }

    static func updatePlaybackDuration(_ seconds: Double) {
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        guard seconds > 0 else { return }
        var nowPlayingInfo = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = seconds
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        #endif
    }

    private nonisolated static let remoteCommandTimeout: DispatchTimeInterval = .seconds(2)

    private nonisolated static func performRemoteCommand(
        _ action: @escaping @Sendable () async -> Void
    ) -> MPRemoteCommandHandlerStatus {
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            await action()
            semaphore.signal()
        }
        let result = semaphore.wait(timeout: .now() + remoteCommandTimeout)
        return result == .success ? .success : .commandFailed
    }

    nonisolated static func setupRemoteCommands(
        play: (@Sendable () async -> Void)? = nil,
        pause: (@Sendable () async -> Void)? = nil,
        togglePlayPause: (@Sendable () async -> Void)? = nil,
        nextTrack: (@Sendable () async -> Void)? = nil,
        previousTrack: (@Sendable () async -> Void)? = nil
    ) {
        #if os(iOS) || os(tvOS)
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
        center.nextTrackCommand.removeTarget(nil)
        center.previousTrackCommand.removeTarget(nil)

        if let play {
            center.playCommand.isEnabled = true
            center.playCommand.addTarget { _ in
                performRemoteCommand(play)
            }
        } else {
            center.playCommand.isEnabled = false
        }

        if let pause {
            center.pauseCommand.isEnabled = true
            center.pauseCommand.addTarget { _ in
                performRemoteCommand(pause)
            }
        } else {
            center.pauseCommand.isEnabled = false
        }

        if let togglePlayPause {
            center.togglePlayPauseCommand.isEnabled = true
            center.togglePlayPauseCommand.addTarget { _ in
                performRemoteCommand(togglePlayPause)
            }
        } else {
            center.togglePlayPauseCommand.isEnabled = false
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
