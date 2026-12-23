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

    init(
        id: String = "current",
        folderName: String,
        fileURLPath: String,
        isLooping: Bool,
        isShuffled: Bool,
        shuffledURLPaths: [String]
    ) {
        self.id = id
        self.folderName = folderName
        self.fileURLPath = fileURLPath
        self.isLooping = isLooping
        self.isShuffled = isShuffled
        self.shuffledURLPaths = shuffledURLPaths
    }
}
