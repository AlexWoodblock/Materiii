import Foundation
import SwiftData

@Model
final class PlaybackStateModel {
    var id: String
    var folderName: String
    var fileURLPath: String
    var isLooping: Bool
    var isShuffled: Bool
    var shuffledURLPaths: [String]
    var hasCachedMetadata: Bool?
    var metadataTitle: String?
    var metadataAuthor: String?
    var metadataGame: String?
    var metadataSystem: String?
    var metadataDurationSeconds: Double?

    init(
        id: String = "current",
        folderName: String,
        fileURLPath: String,
        isLooping: Bool,
        isShuffled: Bool,
        shuffledURLPaths: [String],
        hasCachedMetadata: Bool? = nil,
        metadataTitle: String? = nil,
        metadataAuthor: String? = nil,
        metadataGame: String? = nil,
        metadataSystem: String? = nil,
        metadataDurationSeconds: Double? = nil
    ) {
        self.id = id
        self.folderName = folderName
        self.fileURLPath = fileURLPath
        self.isLooping = isLooping
        self.isShuffled = isShuffled
        self.shuffledURLPaths = shuffledURLPaths
        self.hasCachedMetadata = hasCachedMetadata
        self.metadataTitle = metadataTitle
        self.metadataAuthor = metadataAuthor
        self.metadataGame = metadataGame
        self.metadataSystem = metadataSystem
        self.metadataDurationSeconds = metadataDurationSeconds
    }
}
