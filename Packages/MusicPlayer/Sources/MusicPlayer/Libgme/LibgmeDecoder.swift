import CLibgme
import Core
import Foundation

enum LibgmeError: Error {
    case fileDoesNotExist(URL)
    case unsupportedFormat(MusicFormat)
    case openFailed(String)
    case openFailedWithDetails(
        error: String,
        fileExtension: String,
        detectedHeader: String,
        headerBytes: String
    )
    case startTrackFailed(String)
    case renderFailed(String)
    case decoderNotLinked
}

extension LibgmeError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case let .fileDoesNotExist(url):
            String(localized: .errorFileDoesNotExist(url.path))
        case let .unsupportedFormat(format):
            String(localized: .errorUnsupportedMusicFormat(String(describing: format)))
        case let .openFailed(message):
            String(localized: .errorOpenFailed(message))
        case let .openFailedWithDetails(error, fileExtension, detectedHeader, headerBytes):
            String(localized: .errorOpenFailedWithDetails(
                error,
                fileExtension,
                detectedHeader,
                headerBytes
            ))
        case let .startTrackFailed(message):
            String(localized: .errorStartTrackFailed(message))
        case let .renderFailed(message):
            String(localized: .errorRenderAudioFailed(message))
        case .decoderNotLinked:
            String(localized: .errorDecoderNotLinked)
        }
    }
}

final class LibgmeDecoder: AudioDecoder, @unchecked Sendable {
    private static let defaultOptions: MusicPlayerOptions = [.looping]
    private static let millisecondsPerSecond = 1000.0
    private static let outputChannelCount: Int64 = 2
    private static let headerByteCount = 8
    private static let headerSignatureLength = 4
    private static let unavailableDetail = "-"

    private struct TrackInfo {
        let metadata: MusicMetadata
        let totalFrames: Int64?
    }

    let path: URL
    let sampleRate: Int32

    private let lock = NSLock()
    private var emulator: OpaquePointer?
    private let trackIndex = 0
    let metadata: MusicMetadata
    private var options: MusicPlayerOptions = LibgmeDecoder.defaultOptions

    private var renderedFrames: Int64 = 0
    private var isRestartPending = false
    private let trackTotalFrames: Int64?

    init(path: URL, sampleRate: Int32) throws {
        self.path = path
        self.sampleRate = sampleRate

        let emulator = try Self.openEmulator(at: path, sampleRate: sampleRate)
        self.emulator = emulator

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
        metadata = trackInfo.metadata
        trackTotalFrames = trackInfo.totalFrames
        renderedFrames = 0
    }

    static func readMetadata(path: URL, sampleRate: Int32) throws -> MusicMetadata {
        let emulator = try openEmulator(at: path, sampleRate: sampleRate)
        defer {
            gme_delete(emulator)
        }
        return Self.loadTrackInfo(
            from: emulator,
            sampleRate: sampleRate,
            trackIndex: 0
        ).metadata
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

        if let trackTotalFrames, !isLooping, renderedFrames >= trackTotalFrames {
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

    func set(options: MusicPlayerOptions) throws {
        lock.lock()
        defer {
            lock.unlock()
        }

        guard let emulator else {
            throw LibgmeError.decoderNotLinked
        }

        let wasLooping = self.options.contains(.looping)
        self.options = options
        Self.apply(options: options, to: emulator)

        if wasLooping, !options.contains(.looping),
           let trackTotalFrames, trackTotalFrames > 0,
           renderedFrames >= trackTotalFrames
        {
            renderedFrames %= trackTotalFrames
        }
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

    private static func openEmulator(at path: URL, sampleRate: Int32) throws -> OpaquePointer {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw LibgmeError.fileDoesNotExist(path)
        }

        var openedEmulator: OpaquePointer?
        let openError = path.path.withCString { filePath in
            gme_open_file(filePath, &openedEmulator, sampleRate)
        }

        if let openError {
            let headerDetails = fileHeaderDetails(at: path)
            throw LibgmeError.openFailedWithDetails(
                error: String(cString: openError),
                fileExtension: path.pathExtension.lowercased(),
                detectedHeader: headerDetails.detectedFormat,
                headerBytes: headerDetails.headerBytes
            )
        }

        guard let emulator = openedEmulator else {
            throw LibgmeError.openFailed("libgme did not return an emulator")
        }
        return emulator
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
                metadata: MusicMetadata(title: nil, author: nil, game: nil, system: nil, duration: nil),
                totalFrames: nil
            )
        }

        guard let trackInfo else {
            return TrackInfo(
                metadata: MusicMetadata(title: nil, author: nil, game: nil, system: nil, duration: nil),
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
                system: Self.metadataString(from: trackInfo.pointee.system),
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

    private static func fileHeaderDetails(
        at url: URL
    ) -> (detectedFormat: String, headerBytes: String) {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return (unavailableDetail, unavailableDetail)
        }
        defer {
            try? handle.close()
        }
        guard let data = try? handle.read(upToCount: headerByteCount), !data.isEmpty else {
            return (unavailableDetail, unavailableDetail)
        }

        let bytes = Array(data.prefix(headerByteCount))
        let headerBytes = bytes
            .map { String(format: "%02X", $0) }
            .joined(separator: " ")
        guard bytes.count >= headerSignatureLength else {
            return (unavailableDetail, headerBytes)
        }

        let signatureData = Data(bytes.prefix(headerSignatureLength))
        let detectedFormat = signatureData.withUnsafeBytes { rawBuffer -> String in
            guard let baseAddress = rawBuffer.baseAddress else {
                return unavailableDetail
            }
            let identified = String(cString: gme_identify_header(baseAddress))
            return identified.isEmpty ? unavailableDetail : identified
        }
        return (detectedFormat, headerBytes)
    }

    deinit {
        if let emulator {
            gme_delete(emulator)
        }
    }
}
