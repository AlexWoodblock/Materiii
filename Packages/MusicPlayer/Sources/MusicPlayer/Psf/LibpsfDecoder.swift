import CLibaopsf
import Core
import Foundation

enum PsfError: Error {
    case fileDoesNotExist(URL)
    case unsupportedFormat
    case invalidPSFFile(String)
    case startFailed(String)
    case renderFailed(String)
    case decompressFailed
    case psf2NotSupported
    case libraryNotFound(String)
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
        case .decompressFailed:
            String(localized: .errorDecompressFailed)
        case .psf2NotSupported:
            String(localized: .errorPsf2NotSupported)
        case let .libraryNotFound(name):
            String(localized: .errorLibraryNotFound(name))
        }
    }
}

final class LibpsfDecoder: AudioDecoder, @unchecked Sendable {
    static let defaultOptions: MusicPlayerOptions = [.looping]
    static let millisecondsPerSecond = 1000.0
    static let outputChannelCount: Int64 = 2
    static let sampleRate: Int32 = 44100

    private static let psfExtension = "psf"
    private static let minipsfExtension = "minipsf"
    private static let psf2Extension = "psf2"
    private static let playStationSystemName = "PlayStation"
    private static let playStation2SystemName = "PlayStation 2"

    private struct Section {
        let data: Data
    }

    let path: URL
    let metadata: MusicMetadata
    var sampleRate: Int32 {
        Self.sampleRate
    }

    private let lock = NSLock()
    private var state: UnsafeMutablePointer<psx_state>?
    private var renderedFrames: Int64 = 0
    private var options: MusicPlayerOptions = LibpsfDecoder.defaultOptions
    private var trackTotalFrames: Int64?

    init(path: URL) throws {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw PsfError.fileDoesNotExist(path)
        }

        self.path = path

        let fileData = try Data(contentsOf: path)
        let tags = Self.parseTags(from: fileData)
        metadata = Self.makeMetadata(from: tags, path: path)

        if fileData.count >= 4, fileData.prefix(4) == Data([0x50, 0x53, 0x46, 0x02]) {
            throw PsfError.psf2NotSupported
        }

        if fileData.count >= 8, fileData.prefix(8) == Data("PS-X EXE".utf8) {
            try initializePS1(with: [Section(data: fileData)], first: 1)
            return
        }

        guard fileData.count >= 16, fileData.prefix(3) == Data("PSF".utf8) else {
            throw PsfError.invalidPSFFile(String(localized: .errorUnknownFileFormat))
        }

        let ownSections = try Self.parsePSF1Sections(from: fileData)

        try initializePS1(with: ownSections, tags: tags)
    }

    static func readMetadata(path: URL) throws -> MusicMetadata {
        guard FileManager.default.fileExists(atPath: path.path) else {
            throw PsfError.fileDoesNotExist(path)
        }

        let fileData = try Data(contentsOf: path)
        let tags = Self.parseTags(from: fileData)
        let metadata = Self.makeMetadata(from: tags, path: path)

        if fileData.count >= 4, fileData.prefix(4) == Data([0x50, 0x53, 0x46, 0x02]) {
            throw PsfError.psf2NotSupported
        }

        if fileData.count >= 8, fileData.prefix(8) == Data("PS-X EXE".utf8) {
            return metadata
        }

        guard fileData.count >= 16, fileData.prefix(3) == Data("PSF".utf8) else {
            throw PsfError.invalidPSFFile(String(localized: .errorUnknownFileFormat))
        }

        return metadata
    }

    func render(into buffer: UnsafeMutablePointer<Int16>, sampleCount: Int32) throws {
        lock.lock()
        defer { lock.unlock() }

        guard let state else {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            throw PsfError.startFailed(String(localized: .errorDecoderNotInitialized))
        }

        let frameCount = sampleCount / 2

        if options.contains(.looping) == false,
           let trackTotalFrames, renderedFrames >= trackTotalFrames
        {
            buffer.initialize(repeating: 0, count: Int(sampleCount))
            return
        }

        let result = psf_gen(state, buffer, UInt32(frameCount))
        if result == AO_FAIL {
            if options.contains(.looping) {
                try restartTrack()
                _ = psf_gen(state, buffer, UInt32(frameCount))
            } else {
                buffer.initialize(repeating: 0, count: Int(sampleCount))
                return
            }
        }

        renderedFrames += Int64(frameCount)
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

        guard let state else {
            throw PsfError.startFailed(String(localized: .errorDecoderNotInitialized))
        }

        psf_command(state, Int32(COMMAND_RESTART), 0)
        renderedFrames = 0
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

    private func initializePS1(with sections: [Section], tags: [String: String]) throws {
        let stateSize = psx_get_state_size(1)
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(stateSize), alignment: 16)
        raw.initializeMemory(as: UInt8.self, repeating: 0, count: Int(stateSize))
        let statePtr = raw.bindMemory(to: psx_state.self, capacity: 1)
        state = statePtr

        psx_set_refresh(statePtr, 60)

        if let libName = tags["_lib"] {
            let libURL = URL(fileURLWithPath: libName, relativeTo: path.deletingLastPathComponent()).standardized
            guard FileManager.default.fileExists(atPath: libURL.path) else {
                throw PsfError.libraryNotFound(libName)
            }
            let libData = try Data(contentsOf: libURL)
            if libData.prefix(8) == Data("PS-X EXE".utf8) {
                try loadSections([Section(data: libData)], state: statePtr, first: 1)
            } else {
                let libSections = try Self.parsePSF1Sections(from: libData)
                try loadSections(libSections, state: statePtr, first: 1)
            }
            try loadSections(sections, state: statePtr, first: 0)
        } else {
            try loadSections(sections, state: statePtr, first: 1)
        }

        let startResult = psf_start(statePtr)
        if startResult == AO_FAIL {
            let error = psx_get_last_error(statePtr)
                .map { String(cString: $0) } ?? String(localized: .errorStartFailed)
            throw PsfError.startFailed(error)
        }

        if let lengthMs = Self.parseLength(tags["_length"] ?? tags["length"]) {
            let totalFrames = Int64((Double(lengthMs) / Self.millisecondsPerSecond) * Double(Self.sampleRate))
            trackTotalFrames = totalFrames
        }
    }

    private func loadSections(_ sections: [Section], state: UnsafeMutablePointer<psx_state>, first: UInt32) throws {
        for (index, section) in sections.enumerated() {
            let f: UInt32 = (index == 0 && first != 0) ? 1 : 0
            let result = section.data.withUnsafeBytes { (ptr: UnsafeRawBufferPointer) -> UInt32 in
                guard let base = ptr.baseAddress?.assumingMemoryBound(to: UInt8.self) else {
                    return 0xFFFF_FFFF
                }
                return psf_load_section(state, base, UInt32(section.data.count), f)
            }
            if result == 0xFFFF_FFFF {
                let error = psx_get_last_error(state)
                    .map { String(cString: $0) } ?? String(localized: .errorSectionLoadFailed)
                throw PsfError.invalidPSFFile(error)
            }
        }
    }

    private func initializePS1(with sections: [Section], first: UInt32) throws {
        let stateSize = psx_get_state_size(1)
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(stateSize), alignment: 16)
        raw.initializeMemory(as: UInt8.self, repeating: 0, count: Int(stateSize))
        let statePtr = raw.bindMemory(to: psx_state.self, capacity: 1)
        state = statePtr

        psx_set_refresh(statePtr, 60)

        try loadSections(sections, state: statePtr, first: first)

        let startResult = psf_start(statePtr)
        if startResult == AO_FAIL {
            let error = psx_get_last_error(statePtr)
                .map { String(cString: $0) } ?? String(localized: .errorStartFailed)
            throw PsfError.startFailed(error)
        }
    }

    private func restartTrack() throws {
        guard let state else {
            throw PsfError.startFailed(String(localized: .errorDecoderNotInitialized))
        }
        psf_command(state, Int32(COMMAND_RESTART), 0)
        renderedFrames = 0
    }

    private static func parsePSF1Sections(from data: Data) throws -> [Section] {
        guard data.count > 16 else {
            throw PsfError.invalidPSFFile(String(localized: .errorFileTooSmallForPSFHeader))
        }

        let reservedSize = Int(data[4])
        let numSections = data.withUnsafeBytes { ptr in
            ptr.load(fromByteOffset: 6, as: UInt16.self)
        }

        let compressedStart = 16 + reservedSize
        let compressedEnd = findCompressedDataEnd(in: data, start: compressedStart)

        if numSections == 0 {
            let rawSectionData = data.subdata(in: compressedStart ..< compressedEnd)
            let decompressed = try decompressZlibAuto(rawSectionData)
            return [Section(data: decompressed)]
        }

        var offset = compressedStart
        var sections: [Section] = []

        for _ in 0 ..< numSections {
            guard offset + 8 <= data.count else {
                break
            }

            let uncompressedSize = data.withUnsafeBytes { ptr in
                ptr.load(fromByteOffset: offset, as: UInt32.self)
            }
            let compressedSize = data.withUnsafeBytes { ptr in
                ptr.load(fromByteOffset: offset + 4, as: UInt32.self)
            }
            offset += 8

            guard offset + Int(compressedSize) <= compressedEnd else {
                throw PsfError.invalidPSFFile(String(localized: .errorSectionDataOverrun))
            }

            let sectionData = data.subdata(in: offset ..< offset + Int(compressedSize))
            offset += Int(compressedSize)

            if Int(uncompressedSize) == Int(compressedSize) || Int(compressedSize) == 0 {
                sections.append(Section(data: sectionData))
            } else {
                let decompressed = try decompressZlib(sectionData, uncompressedSize: Int(uncompressedSize))
                sections.append(Section(data: decompressed))
            }
        }

        return sections
    }

    private static func findCompressedDataEnd(in data: Data, start _: Int) -> Int {
        guard let tagRange = data.range(of: Data("[TAG]".utf8)) else {
            return data.count
        }
        return tagRange.lowerBound
    }

    private static func decompressZlib(_ data: Data, uncompressedSize: Int) throws -> Data {
        var result = Data(count: uncompressedSize)
        let decoded = try result.withUnsafeMutableBytes { destPtr in
            try data.withUnsafeBytes { srcPtr in
                guard let src = srcPtr.baseAddress, let dest = destPtr.baseAddress else {
                    throw PsfError.decompressFailed
                }
                let ret = psf_decompress_zlib(
                    src.assumingMemoryBound(to: UInt8.self),
                    Int32(data.count),
                    dest.assumingMemoryBound(to: UInt8.self),
                    Int32(uncompressedSize)
                )
                guard ret >= 0 else {
                    throw PsfError.decompressFailed
                }
                return Int(ret)
            }
        }
        return decoded == uncompressedSize ? result : result.prefix(decoded)
    }

    private static func decompressZlibAuto(_ data: Data) throws -> Data {
        let bufferSize = max(data.count * 10, 2 * 1024 * 1024)
        var result = Data(count: bufferSize)
        let decoded = try result.withUnsafeMutableBytes { destPtr in
            try data.withUnsafeBytes { srcPtr in
                guard let src = srcPtr.baseAddress, let dest = destPtr.baseAddress else {
                    throw PsfError.decompressFailed
                }
                let ret = psf_decompress_zlib(
                    src.assumingMemoryBound(to: UInt8.self),
                    Int32(data.count),
                    dest.assumingMemoryBound(to: UInt8.self),
                    Int32(bufferSize)
                )
                guard ret >= 0 else {
                    throw PsfError.decompressFailed
                }
                return Int(ret)
            }
        }
        return result.prefix(decoded)
    }

    private static func parseTags(from data: Data) -> [String: String] {
        guard let tagRange = data.range(of: Data("[TAG]".utf8)) else {
            return [:]
        }
        let tagData = data[tagRange.upperBound...]
        guard let tagString = String(data: tagData, encoding: .ascii) else {
            return [:]
        }

        var tags: [String: String] = [:]
        for line in tagString.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(separator: "=", maxSplits: 1)
            if parts.count == 2 {
                let key = String(parts[0]).trimmingCharacters(in: .whitespaces)
                let value = String(parts[1]).trimmingCharacters(in: .whitespaces)
                tags[key] = value
            }
        }
        return tags
    }

    private static func makeMetadata(from tags: [String: String], path: URL) -> MusicMetadata {
        let title = tags["title"] ?? tags["_title"]
        let author = tags["artist"] ?? tags["_artist"] ?? tags["author"] ?? tags["_author"]
        let game = tags["game"] ?? tags["_game"]
        let systemTag = tags["system"] ?? tags["_system"]
        let system: String? = if let systemTag, !systemTag.isEmpty {
            systemTag
        } else {
            Self.fallbackSystemName(for: path)
        }
        let duration: Duration? = if let ms = Self.parseLength(tags["_length"] ?? tags["length"]) {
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
        if let state {
            psf_stop(state)
            state.deallocate()
        }
    }
}
