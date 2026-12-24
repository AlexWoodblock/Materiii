import Foundation

public struct MusicMetadata: Sendable {
    public static let minimumKnownDuration: Duration = .seconds(1)

    public let title: String?
    public let author: String?
    public let game: String?
    public let system: String?
    public let duration: Duration?

    public init(
        title: String?,
        author: String?,
        game: String?,
        system: String?,
        duration: Duration?
    ) {
        self.title = title
        self.author = author
        self.game = game
        self.system = system
        self.duration = duration
    }
}
