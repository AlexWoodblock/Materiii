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
}

actor PlaybackStateManager {
    private static let logger = Logger(label: "PlaybackStateManager")

    private let modelContainer: ModelContainer

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    func save(
        folderName: String,
        fileURLPath: String,
        isLooping: Bool,
        isShuffled: Bool,
        shuffledURLPaths: [String]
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
            if existing != nil {
                record.folderName = folderName
                record.fileURLPath = fileURLPath
                record.isLooping = isLooping
                record.isShuffled = isShuffled
                record.shuffledURLPaths = shuffledURLPaths
            }
            if existing == nil {
                context.insert(record)
            }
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
            return SavedPlaybackState(
                folderName: record.folderName,
                fileURLPath: record.fileURLPath,
                isLooping: record.isLooping,
                isShuffled: record.isShuffled,
                shuffledURLPaths: record.shuffledURLPaths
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
}
