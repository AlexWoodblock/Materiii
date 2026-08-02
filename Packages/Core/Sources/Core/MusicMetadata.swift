import Foundation

public struct MusicMetadata: Sendable {
    public let title: String?
    public let author: String?
    public let game: String?
    public let duration: Duration?

    public init(title: String?, author: String?, game: String?, duration: Duration?) {
        self.title = title
        self.author = author
        self.game = game
        self.duration = duration
    }
}
