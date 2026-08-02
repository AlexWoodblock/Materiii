import CoreData
import Foundation

final class CachedMetadata: NSManagedObject {
    static let entityName = "CachedMetadata"

    enum Key {
        static let urlPath = "urlPath"
        static let title = "title"
        static let author = "author"
        static let game = "game"
        static let durationSeconds = "durationSeconds"
    }

    @NSManaged var urlPath: String
    @NSManaged var title: String?
    @NSManaged var author: String?
    @NSManaged var game: String?
    @NSManaged var durationSeconds: NSNumber?
}
