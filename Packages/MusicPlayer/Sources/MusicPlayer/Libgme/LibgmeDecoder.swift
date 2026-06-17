import Foundation
import AVFoundation
import CLibgme
import Core

enum LibgmeError: Error {
    case fileDoesNotExist(URL)
    case unsupportedFormat(MusicFormat)
    case openFailed(String)
    case startTrackFailed(String)
    case renderFailed(String)
    case decoderNotLinked
}

extension LibgmeError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .fileDoesNotExist(let url):
            return "File does not exist at path: \(url.path)"
        case .unsupportedFormat(let format):
            return "Unsupported music format: \(format)"
        case .openFailed(let message):
            return "Failed to open file: \(message)"
        case .startTrackFailed(let message):
            return "Failed to start track: \(message)"
        case .renderFailed(let message):
            return "Failed to render audio: \(message)"
        case .decoderNotLinked:
            return "Decoder is not linked to an emulator"
        }
    }
}

final class LibgmeDecoder: @unchecked Sendable {
    private static let defaultOptions: MusicPlayerOptions = [.looping]
    private static let millisecondsPerSecond = 1_000.0
    private static let outputChannelCount: Int64 = 2

    private struct TrackInfo {
        let metadata: MusicMetadata
        let totalFrames: Int64?
    }

    let path: URL
    let type: LibgmeMusicType
    let sampleRate: Int32

    private let lock = NSLock()
    private var emulator: OpaquePointer?
    private let trackIndex = 0
    let metadata: MusicMetadata
    private var options: MusicPlayerOptions = LibgmeDecoder.defaultOptions

    private var renderedFrames: Int64 = 0
    private var isRestartPending = false
    private let trackTotalFrames: Int64?

    init(path: URL, type: LibgmeMusicType, sampleRate: Int32) throws {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw LibgmeError.fileDoesNotExist(path)
        }

        self.path = path
        self.type = type
        self.sampleRate = sampleRate

        var openedEmulator: OpaquePointer?
        let openError = path.path.withCString { filePath in
            gme_open_file(filePath, &openedEmulator, Int32(sampleRate))
        }

        if let openError {
            throw LibgmeError.openFailed(String(cString: openError))
        }

        self.emulator = openedEmulator

        guard let emulator else {
            throw LibgmeError.openFailed("libgme did not return an emulator")
        }

        Self.apply(options: options, to: emulator)
        gme_ignore_silence(emulator, 1)

        if let startError = gme_start_track(emulator, Int32(trackIndex)) {
            throw LibgmeError.startTrackFailed(String(cString: startError))
        }

        let trackInfo = Self.loadTrackInfo(
            from: emulator,
            sampleRate: sampleRate,
            trackIndex: trackIndex
        )
        self.metadata = trackInfo.metadata
        self.trackTotalFrames = trackInfo.totalFrames
        self.renderedFrames = 0
    }

    func render(into buffer: UnsafeMutablePointer<Int16>, sampleCount: Int32) throws {
        lock.lock()
        defer {
            lock.unlock()
        }

        guard let emulator else {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            throw LibgmeError.decoderNotLinked
        }

        if isRestartPending {
            try restartTrack(emulator)
        }

        let isLooping = options.contains(.looping)

        if let trackTotalFrames, !isLooping && renderedFrames >= trackTotalFrames {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            return
        }

        if gme_track_ended(emulator) != 0 {
            if isLooping {
                try restartTrack(emulator)
            } else {
                buffer.initialize(repeating: 0, count: Int(sampleCount))
                if let trackTotalFrames {
                    renderedFrames = trackTotalFrames
                }
                return
            }
        }

        let samplesToRender: Int32
        if isLooping {
            samplesToRender = sampleCount
        } else if let trackTotalFrames {
            let remainingFrames = max(trackTotalFrames - renderedFrames, 0)
            let remainingSamples = remainingFrames * Self.outputChannelCount
            samplesToRender = Int32(min(Int64(sampleCount), remainingSamples))
        } else {
            samplesToRender = sampleCount
        }

        if samplesToRender <= 0 {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            if let trackTotalFrames {
                renderedFrames = trackTotalFrames
            }
            return
        }

        if let renderError = gme_play(emulator, samplesToRender, buffer) {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            throw LibgmeError.renderFailed(String(cString: renderError))
        }

        renderedFrames += Int64(samplesToRender) / Self.outputChannelCount
        if samplesToRender < sampleCount {
            let renderedSamples = Int(samplesToRender)
            let totalSamples = Int(sampleCount)
            let ptr = buffer.advanced(by: renderedSamples)
            ptr.initialize(repeating: 0, count: totalSamples - renderedSamples)
        }
    }

    func renderFloat32(
        into audioBufferList: UnsafeMutablePointer<AudioBufferList>,
        frameCount: Int,
        using renderBuffer: LibgmeAudioRenderBuffer
    ) {
        guard renderBuffer.hasCapacity(forFrameCount: frameCount) else {
            renderBuffer.clearFloat32Buffers(audioBufferList, frameCount: frameCount)
            return
        }

        do {
            try renderBuffer.renderInt16Samples(frameCount: frameCount) { samples, sampleCount in
                try render(
                    into: samples,
                    sampleCount: sampleCount
                )
            }
        } catch {
            renderBuffer.clearInt16Samples(frameCount: frameCount)
        }

        renderBuffer.copyInt16SamplesToFloat32(
            audioBufferList,
            frameCount: frameCount
        )
    }

    func set(options: MusicPlayerOptions) throws {
        guard let emulator else {
            throw LibgmeError.decoderNotLinked
        }

        self.options = options
        Self.apply(options: options, to: emulator)
    }

    func requestRestart() throws {
        lock.lock()
        defer {
            lock.unlock()
        }

        guard emulator != nil else {
            throw LibgmeError.decoderNotLinked
        }

        isRestartPending = true
    }

    func hasReachedEnd() -> Bool {
        lock.lock()
        defer {
            lock.unlock()
        }

        guard !options.contains(.looping),
              let trackTotalFrames
        else {
            return false
        }

        return renderedFrames >= trackTotalFrames
    }

    func currentPlaybackDuration() -> Duration {
        lock.lock()
        defer {
            lock.unlock()
        }

        let seconds = Double(renderedFrames) / Double(sampleRate)
        return Duration.seconds(seconds)
    }

    private func restartTrack(_ emulator: OpaquePointer) throws {
        if let startError = gme_start_track(emulator, Int32(trackIndex)) {
            throw LibgmeError.startTrackFailed(String(cString: startError))
        }

        renderedFrames = 0
        isRestartPending = false
    }

    private static func apply(
        options: MusicPlayerOptions,
        to emulator: OpaquePointer
    ) {
        gme_set_autoload_playback_limit(
            emulator,
            options.contains(.looping) ? 0 : 1
        )
    }

    private static func loadTrackInfo(
        from emulator: OpaquePointer,
        sampleRate: Int32,
        trackIndex: Int
    ) -> TrackInfo {
        var trackInfo: UnsafeMutablePointer<gme_info_t>?
        if gme_track_info(emulator, &trackInfo, Int32(trackIndex)) != nil {
            return TrackInfo(
                metadata: MusicMetadata(title: nil, author: nil, game: nil, duration: nil),
                totalFrames: nil
            )
        }

        guard let trackInfo else {
            return TrackInfo(
                metadata: MusicMetadata(title: nil, author: nil, game: nil, duration: nil),
                totalFrames: nil
            )
        }

        defer {
            gme_free_info(trackInfo)
        }

        let lengthMilliseconds = Self.trackLengthMilliseconds(from: trackInfo.pointee)
        let duration = lengthMilliseconds.map { Duration.milliseconds($0) }
        let totalFrames = lengthMilliseconds.map {
            Int64((Double($0) / Self.millisecondsPerSecond) * Double(sampleRate))
        }

        return TrackInfo(
            metadata: MusicMetadata(
                title: Self.metadataString(from: trackInfo.pointee.song),
                author: Self.metadataString(from: trackInfo.pointee.author),
                game: Self.metadataString(from: trackInfo.pointee.game),
                duration: duration
            ),
            totalFrames: totalFrames
        )
    }

    private static func trackLengthMilliseconds(from trackInfo: gme_info_t) -> Int64? {
        if trackInfo.length > 0 {
            return Int64(trackInfo.length)
        }

        if trackInfo.play_length > 0 {
            return Int64(trackInfo.play_length)
        }

        return nil
    }

    private static func metadataString(from cString: UnsafePointer<CChar>?) -> String? {
        guard let cString else {
            return nil
        }

        let string = String(cString: cString)
        return string.isEmpty ? nil : string
    }

    deinit {
        if let emulator {
            gme_delete(emulator)
        }
    }
}
