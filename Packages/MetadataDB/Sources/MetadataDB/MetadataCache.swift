import Foundation
@preconcurrency import CoreData
import Core

public actor MetadataCache {
    private let resolver: any MetadataResolver
    private let container: NSPersistentContainer

    public init(resolver: any MetadataResolver, container: NSPersistentContainer) {
        self.resolver = resolver
        self.container = container
    }

    public func performIndexing(files: [URL]) async throws {
        let normalizedFiles = files.map(Self.normalizedURL)
        let cached = try existingURLs(normalizedFiles)
        let uncached = normalizedFiles.filter { !cached.contains($0) }

        let resolver = self.resolver
        let results = try await withThrowingTaskGroup(of: (URL, MusicMetadata).self) { group in
            for file in uncached {
                group.addTask {
                    let metadata = try await resolver.resolveMetadata(at: file)
                    return (file, metadata)
                }
            }

            var collected: [(URL, MusicMetadata)] = []
            collected.reserveCapacity(uncached.count)
            for try await result in group {
                collected.append(result)
            }
            return collected
        }

        for (url, metadata) in results {
            try store(metadata, for: url)
        }
    }

    public func getMetadata(at url: URL) async throws -> MusicMetadata {
        let normalized = Self.normalizedURL(url)
        if let cached = try fetch(normalized) {
            return cached
        }
        let metadata = try await resolver.resolveMetadata(at: normalized)
        try store(metadata, for: normalized)
        return metadata
    }

    private func existingURLs(_ urls: [URL]) throws -> Set<URL> {
        let paths = urls.map(\.path)
        let request = NSFetchRequest<CachedMetadata>(entityName: CachedMetadata.entityName)
        request.predicate = NSPredicate(format: "%K IN %@", CachedMetadata.Key.urlPath, paths)
        request.includesPropertyValues = false
        let context = container.newBackgroundContext()
        var fetchError: Error?
        var found = Set<URL>()
        context.performAndWait {
            do {
                let records = try context.fetch(request)
                found = Set(records.compactMap { URL(fileURLWithPath: $0.urlPath).standardizedFileURL })
            } catch {
                fetchError = error
            }
        }
        if let fetchError {
            throw fetchError
        }
        return found
    }

    private func fetch(_ url: URL) throws -> MusicMetadata? {
        let request = NSFetchRequest<CachedMetadata>(entityName: CachedMetadata.entityName)
        request.predicate = NSPredicate(format: "%K == %@", CachedMetadata.Key.urlPath, url.path)
        request.fetchLimit = 1
        let context = container.newBackgroundContext()
        var fetchError: Error?
        var result: MusicMetadata?
        context.performAndWait {
            do {
                let records = try context.fetch(request)
                if let record = records.first {
                    result = MusicMetadata(
                        title: record.title,
                        author: record.author,
                        game: record.game,
                        duration: record.durationSeconds.map { Duration.seconds($0.doubleValue) }
                    )
                }
            } catch {
                fetchError = error
            }
        }
        if let fetchError {
            throw fetchError
        }
        return result
    }

    private func store(_ metadata: MusicMetadata, for url: URL) throws {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        var storeError: Error?
        context.performAndWait {
            do {
                let record = CachedMetadata(context: context)
                record.urlPath = url.path
                record.title = metadata.title
                record.author = metadata.author
                record.game = metadata.game
                if let duration = metadata.duration {
                    record.durationSeconds = NSNumber(value: duration.secondsValue)
                } else {
                    record.durationSeconds = nil
                }
                try context.save()
            } catch {
                storeError = error
            }
        }
        if let storeError {
            throw storeError
        }
    }

    private static func normalizedURL(_ url: URL) -> URL {
        url.standardizedFileURL
    }
}

extension Duration {
    fileprivate var secondsValue: Double {
        let (seconds, attoseconds) = components
        return Double(seconds) + Double(attoseconds) * 1e-18
    }
}