import Core
import Foundation
import MetadataDB
import MusicPlayer

struct MusicPlayerMetadataResolver: MetadataResolver {
    func resolveMetadata(at url: URL) async throws -> MusicMetadata {
        guard let format = SystemTypeResolver.resolve(byPath: url.path) else {
            throw ResolverError.unsupportedFormat
        }
        let player = try await MusicPlayerFactory().createMusicPlayer(path: url, format: format)
        return try await player.metadata
    }
}

enum ResolverError: Error {
    case unsupportedFormat
}

extension ResolverError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            String(localized: "error.unsupportedMusicFileFormat")
        }
    }
}
