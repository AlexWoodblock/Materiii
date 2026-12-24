import Core
import Foundation
import Logging
import SwiftData

struct SavedPlaybackState {
    let folderName: String
    let fileURLPath: String
    let isLooping: Bool
    let isShuffled: Bool
    let shuffledURLPaths: [String]
    let metadata: MusicMetadata?
}

actor PlaybackStateManager {
    private static let logger = Logger(label: "PlaybackStateManager")
    private static let secondsInAttosecond = 1e-18

    private let modelContainer: ModelContainer

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    func save(
        folderName: String,
        fileURLPath: String,
        isLooping: Bool,
        isShuffled: Bool,
        shuffledURLPaths: [String],
        metadata: MusicMetadata?
    ) {
        let context = ModelContext(modelContainer)
        do {
            let existing = try fetch(context: context)
            let record = existing ?? PlaybackStateModel(
                folderName: folderName,
                fileURLPath: fileURLPath,
                isLooping: isLooping,
                isShuffled: isShuffled,
                shuffledURLPaths: shuffledURLPaths
            )
            if existing == nil {
                context.insert(record)
            }
            record.folderName = folderName
            record.fileURLPath = fileURLPath
            record.isLooping = isLooping
            record.isShuffled = isShuffled
            record.shuffledURLPaths = shuffledURLPaths
            record.hasCachedMetadata = metadata != nil
            record.metadataTitle = metadata?.title
            record.metadataAuthor = metadata?.author
            record.metadataGame = metadata?.game
            record.metadataSystem = metadata?.system
            record.metadataDurationSeconds = metadata?.duration.map { Self.seconds(from: $0) }
            try context.save()
        } catch {
            Self.logger.error("Failed to save playback state", metadata: [
                "error": .string(error.localizedDescription),
            ])
        }
    }

    func load() -> SavedPlaybackState? {
        let context = ModelContext(modelContainer)
        do {
            guard let record = try fetch(context: context) else { return nil }
            let metadata = Self.metadata(from: record)
            return SavedPlaybackState(
                folderName: record.folderName,
                fileURLPath: record.fileURLPath,
                isLooping: record.isLooping,
                isShuffled: record.isShuffled,
                shuffledURLPaths: record.shuffledURLPaths,
                metadata: metadata
            )
        } catch {
            Self.logger.error("Failed to load playback state", metadata: [
                "error": .string(error.localizedDescription),
            ])
            return nil
        }
    }

    func clear() {
        let context = ModelContext(modelContainer)
        do {
            if let record = try fetch(context: context) {
                context.delete(record)
                try context.save()
            }
        } catch {
            Self.logger.error("Failed to clear playback state", metadata: [
                "error": .string(error.localizedDescription),
            ])
        }
    }

    private func fetch(context: ModelContext) throws -> PlaybackStateModel? {
        var descriptor = FetchDescriptor<PlaybackStateModel>(
            predicate: #Predicate { $0.id == "current" }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private static func metadata(from record: PlaybackStateModel) -> MusicMetadata? {
        guard record.hasCachedMetadata == true else { return nil }
        return MusicMetadata(
            title: record.metadataTitle,
            author: record.metadataAuthor,
            game: record.metadataGame,
            system: record.metadataSystem,
            duration: record.metadataDurationSeconds.map { Duration.seconds($0) }
        )
    }

    private static func seconds(from duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) + Double(components.attoseconds) * secondsInAttosecond
    }
}
