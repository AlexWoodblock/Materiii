import Core
import Foundation
import MetadataDB
import MusicPlayer

struct MusicPlayerMetadataResolver: MetadataResolver {
    func resolveMetadata(at url: URL) async throws -> MusicMetadata {
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            throw ResolverError.unsupportedFormat
        }
        return try MusicPlayerFactory().loadMetadata(path: url, format: format)
    }
}

enum ResolverError: Error {
    case unsupportedFormat
}

extension ResolverError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            String(localized: .errorUnsupportedMusicFileFormat)
        }
    }
}
