import Foundation
import Core

public protocol MetadataResolver: Sendable {
    func resolveMetadata(at url: URL) async throws -> MusicMetadata
}