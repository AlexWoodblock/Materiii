import Core
import Foundation

public protocol MetadataResolver: Sendable {
    func resolveMetadata(at url: URL) async throws -> MusicMetadata
}
