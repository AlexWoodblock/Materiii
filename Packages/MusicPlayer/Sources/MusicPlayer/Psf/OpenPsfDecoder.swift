import COpenPSF
import Core
import Foundation

enum PsfError: Error {
    case fileDoesNotExist(URL)
    case unsupportedFormat
    case invalidPSFFile(String)
    case startFailed(String)
    case renderFailed(String)
    case psf2NotSupported
}

extension PsfError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case let .fileDoesNotExist(url):
            String(localized: .errorFileDoesNotExist(url.path))
        case .unsupportedFormat:
            String(localized: .errorUnsupportedPSFFormat)
        case let .invalidPSFFile(message):
            String(localized: .errorInvalidPSFFile(message))
        case let .startFailed(message):
            String(localized: .errorStartPSFTrackFailed(message))
        case let .renderFailed(message):
            String(localized: .errorRenderPSFAudioFailed(message))
        case .psf2NotSupported:
            String(localized: .errorPsf2NotSupported)
        }
    }
}

final class OpenPsfDecoder: AudioDecoder, @unchecked Sendable {
    static let defaultOptions: MusicPlayerOptions = [.looping]
    static let millisecondsPerSecond = 1000.0
    static let outputChannelCount: Int64 = 2
    static let sampleRate: Int32 = 44100

    private static let psfExtension = "psf"
    private static let minipsfExtension = "minipsf"
    private static let psf2Extension = "psf2"
    private static let playStationSystemName = "PlayStation"
    private static let playStation2SystemName = "PlayStation 2"
    private static let defaultLengthMilliseconds: Int32 = 170_000
    private static let defaultFadeMilliseconds: Int32 = 10000
    private static let maximumDecodeFrames = 1024
    private static let psf2Magic = Data([0x50, 0x53, 0x46, 0x02])

    private static let coreInitialized: Bool = openpsf_initialize_psx_core_embedded()

    let path: URL
    let metadata: MusicMetadata
    var sampleRate: Int32 {
        Self.sampleRate
    }

    private let lock = NSLock()
    private var psf: OpaquePointer?
    private var renderedFrames: Int64 = 0
    private var options: MusicPlayerOptions = OpenPsfDecoder.defaultOptions
    private var trackTotalFrames: Int64?

    init(path: URL) throws {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw PsfError.fileDoesNotExist(path)
        }

        self.path = path

        if try Self.hasPrefix(path: path, bytes: Self.psf2Magic) {
            throw PsfError.psf2NotSupported
        }

        guard Self.coreInitialized else {
            throw PsfError.startFailed(String(localized: .errorStartFailed))
        }

        guard let created = openpsf_create() else {
            throw PsfError.startFailed(String(localized: .errorStartFailed))
        }

        guard openpsf_open_ext(
            created,
            path.path,
            true,
            Self.defaultLengthMilliseconds,
            Self.defaultFadeMilliseconds
        ) else {
            let message = Self.lastErrorMessage(for: created, fallback: String(localized: .errorStartFailed))
            openpsf_destroy(created)
            throw PsfError.invalidPSFFile(message)
        }

        psf = created
        let tags = Self.readTags(from: created)
        metadata = Self.makeMetadata(from: tags, path: path)
        trackTotalFrames = Self.parseLength(tags["_length"] ?? tags["length"]).map {
            Int64((Double($0) / Self.millisecondsPerSecond) * Double(Self.sampleRate))
        }
    }

    static func readMetadata(path: URL) throws -> MusicMetadata {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw PsfError.fileDoesNotExist(path)
        }

        if try hasPrefix(path: path, bytes: psf2Magic) {
            throw PsfError.psf2NotSupported
        }

        guard let created = openpsf_create() else {
            throw PsfError.startFailed(String(localized: .errorStartFailed))
        }
        defer { openpsf_destroy(created) }

        guard openpsf_open_metadata(created, path.path) else {
            let message = lastErrorMessage(for: created, fallback: String(localized: .errorUnknownFileFormat))
            throw PsfError.invalidPSFFile(message)
        }

        let tags = readTags(from: created)
        return makeMetadata(from: tags, path: path)
    }

    func render(into buffer: UnsafeMutablePointer<Int16>, sampleCount: Int32) throws {
        lock.lock()
        defer { lock.unlock() }

        guard sampleCount > 0 else { return }
        buffer.initialize(repeating: 0, count: Int(sampleCount))

        guard let psf else {
            throw PsfError.startFailed(String(localized: .errorDecoderNotInitialized))
        }

        let totalFrames = Int(sampleCount) / 2
        guard totalFrames > 0 else { return }

        if options.contains(.looping) == false,
           let trackTotalFrames,
           renderedFrames >= trackTotalFrames
        {
            return
        }

        var framesFilled = 0
        while framesFilled < totalFrames {
            var framesToRequest = min(totalFrames - framesFilled, Self.maximumDecodeFrames)

            if options.contains(.looping) == false,
               let trackTotalFrames
            {
                let remaining = trackTotalFrames - renderedFrames - Int64(framesFilled)
                if remaining <= 0 {
                    break
                }
                framesToRequest = min(framesToRequest, Int(remaining))
            }

            let result = openpsf_decode(
                psf,
                buffer.advanced(by: framesFilled * 2),
                Int32(framesToRequest)
            )

            if result < 0 {
                let message = Self.lastErrorMessage(for: psf, fallback: String(localized: .errorDecoderNotInitialized))
                throw PsfError.renderFailed(message)
            }

            if result == 0 {
                if options.contains(.looping) {
                    guard openpsf_rewind(psf) else {
                        let message = Self.lastErrorMessage(for: psf, fallback: String(localized: .errorStartFailed))
                        throw PsfError.renderFailed(message)
                    }
                    continue
                }
                break
            }

            framesFilled += Int(result)
        }

        renderedFrames += Int64(framesFilled)
    }

    func set(options: MusicPlayerOptions) throws {
        lock.lock()
        defer {
            lock.unlock()
        }

        let wasLooping = self.options.contains(.looping)
        self.options = options

        if wasLooping, !options.contains(.looping),
           let trackTotalFrames, trackTotalFrames > 0,
           renderedFrames >= trackTotalFrames
        {
            renderedFrames %= trackTotalFrames
        }
    }

    func requestRestart() throws {
        lock.lock()
        defer { lock.unlock() }

        try restartTrackLocked()
    }

    func hasReachedEnd() -> Bool {
        lock.lock()
        defer { lock.unlock() }

        guard !options.contains(.looping),
              let trackTotalFrames
        else {
            return false
        }

        return renderedFrames >= trackTotalFrames
    }

    func currentPlaybackDuration() -> Duration {
        lock.lock()
        defer { lock.unlock() }

        let seconds = Double(renderedFrames) / Double(Self.sampleRate)
        return Duration.seconds(seconds)
    }

    private func restartTrackLocked() throws {
        guard let psf else {
            throw PsfError.startFailed(String(localized: .errorDecoderNotInitialized))
        }

        guard openpsf_rewind(psf) else {
            let message = Self.lastErrorMessage(for: psf, fallback: String(localized: .errorStartFailed))
            throw PsfError.startFailed(message)
        }

        renderedFrames = 0
    }

    private static func hasPrefix(path: URL, bytes: Data) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: path)
        defer { try? handle.close() }
        let header = try handle.read(upToCount: bytes.count) ?? Data()
        return header == bytes
    }

    private static func readTags(from psf: OpaquePointer) -> [String: String] {
        let count = Int(openpsf_get_tag_count(psf))
        var tags: [String: String] = [:]
        for index in 0 ..< count {
            guard let namePointer = openpsf_get_tag_name(psf, Int32(index)),
                  let valuePointer = openpsf_get_tag_value(psf, Int32(index))
            else {
                continue
            }
            let name = String(cString: namePointer)
            let value = String(cString: valuePointer)
            guard !name.isEmpty else { continue }
            tags[name.lowercased()] = value
        }
        return tags
    }

    private static func lastErrorMessage(for psf: OpaquePointer, fallback: String) -> String {
        guard let pointer = openpsf_get_last_error(psf) else {
            return fallback
        }
        let message = String(cString: pointer)
        return message.isEmpty ? fallback : message
    }

    private static func makeMetadata(from tags: [String: String], path: URL) -> MusicMetadata {
        let title = firstNonEmpty(tags["title"], tags["_title"])
        let author = firstNonEmpty(tags["artist"], tags["_artist"], tags["author"], tags["_author"])
        let game = firstNonEmpty(tags["game"], tags["_game"])
        let systemTag = firstNonEmpty(tags["system"], tags["_system"])
        let system: String? = if let systemTag {
            systemTag
        } else {
            fallbackSystemName(for: path)
        }
        let duration: Duration? = if let ms = parseLength(tags["_length"] ?? tags["length"]) {
            Duration.milliseconds(Int64(ms))
        } else {
            nil
        }
        return MusicMetadata(
            title: title,
            author: author,
            game: game,
            system: system,
            duration: duration
        )
    }

    private static func firstNonEmpty(_ values: String?...) -> String? {
        for value in values {
            if let value, !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func fallbackSystemName(for path: URL) -> String? {
        switch path.pathExtension.lowercased() {
        case psfExtension,
             minipsfExtension:
            playStationSystemName
        case psf2Extension:
            playStation2SystemName
        default:
            nil
        }
    }

    private static func parseLength(_ string: String?) -> Double? {
        guard let string else { return nil }

        if let ms = Double(string) {
            return ms
        }

        let parts = string.split(separator: ":")
        if parts.count == 2,
           let minutes = Double(parts[0]),
           let seconds = Double(parts[1])
        {
            return (minutes * 60 + seconds) * 1000
        }

        return nil
    }

    deinit {
        if let psf {
            openpsf_close(psf)
            openpsf_destroy(psf)
        }
    }
}
