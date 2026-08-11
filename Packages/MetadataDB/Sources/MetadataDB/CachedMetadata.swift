import Foundation
import SwiftData

@Model
final class CachedMetadata {
    #Index<CachedMetadata>([\.creationTime])

    @Attribute(.unique)
    var urlPath: String
    var title: String?
    var author: String?
    var game: String?
    var durationSeconds: Double?
    var creationTime: Date

    init(
        urlPath: String,
        title: String? = nil,
        author: String? = nil,
        game: String? = nil,
        durationSeconds: Double? = nil,
        creationTime: Date = Date()
    ) {
        self.urlPath = urlPath
        self.title = title
        self.author = author
        self.game = game
        self.durationSeconds = durationSeconds
        self.creationTime = creationTime
    }
}
