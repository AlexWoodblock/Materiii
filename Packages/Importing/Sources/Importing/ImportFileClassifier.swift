import Core
import Foundation

public struct ImportFileClassifier: Sendable {
    public let musicFiles: [URL]
    public let supportFiles: [URL]

    public init(urls: [URL]) {
        musicFiles = urls.filter { SystemTypeResolver.resolve(byPath: $0.path) != nil }
        supportFiles = urls.filter { SystemTypeResolver.isSupportFile(byPath: $0.path) }
    }
}
