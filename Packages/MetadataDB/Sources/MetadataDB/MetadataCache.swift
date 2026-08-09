import Core
@preconcurrency import CoreData
import Foundation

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

        let resolver = resolver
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

        try store(results)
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

    public func getMetadata(for urls: [URL]) async throws -> [URL: MusicMetadata] {
        let normalized = urls.map(Self.normalizedURL)
        let cached = try fetchAll(normalized)
        let uncached = normalized.filter { cached[$0] == nil }

        guard !uncached.isEmpty else { return cached }

        let resolver = resolver
        let resolved = try await withThrowingTaskGroup(of: (URL, MusicMetadata).self) { group in
            for file in uncached {
                group.addTask {
                    if let metadata = try? await resolver.resolveMetadata(at: file) {
                        return (file, metadata)
                    }
                    let fallback = MusicMetadata(
                        title: file.deletingPathExtension().lastPathComponent,
                        author: String(localized: "metadata.unknown"),
                        game: nil,
                        duration: nil
                    )
                    return (file, fallback)
                }
            }
            var collected: [(URL, MusicMetadata)] = []
            collected.reserveCapacity(uncached.count)
            for try await result in group {
                collected.append(result)
            }
            return collected
        }

        try store(resolved)
        var all = cached
        for (key, value) in resolved {
            all[key] = value
        }
        return all
    }

    private func store(_ results: [(URL, MusicMetadata)]) throws {
        guard !results.isEmpty else { return }
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        try context.performAndWait {
            for (url, metadata) in results {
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
            }
            try context.save()
        }
    }

    private func existingURLs(_ urls: [URL]) throws -> Set<URL> {
        let paths = urls.map(\.path)
        let request = NSFetchRequest<CachedMetadata>(entityName: CachedMetadata.entityName)
        request.predicate = NSPredicate(format: "%K IN %@", CachedMetadata.Key.urlPath, paths)
        request.includesPropertyValues = false
        let context = container.newBackgroundContext()
        let outcome: Result<Set<URL>, Error> = context.performAndWait {
            do {
                let records = try context.fetch(request)
                let found = Set(records.compactMap { URL(fileURLWithPath: $0.urlPath).standardizedFileURL })
                return .success(found)
            } catch {
                return .failure(error)
            }
        }
        return try outcome.get()
    }

    private func fetch(_ url: URL) throws -> MusicMetadata? {
        let request = NSFetchRequest<CachedMetadata>(entityName: CachedMetadata.entityName)
        request.predicate = NSPredicate(format: "%K == %@", CachedMetadata.Key.urlPath, url.path)
        request.fetchLimit = 1
        let context = container.newBackgroundContext()
        let outcome: Result<MusicMetadata?, Error> = context.performAndWait {
            do {
                let records = try context.fetch(request)
                if let record = records.first {
                    return .success(MusicMetadata(
                        title: record.title,
                        author: record.author,
                        game: record.game,
                        duration: record.durationSeconds.map { Duration.seconds($0.doubleValue) }
                    ))
                }
                return .success(nil)
            } catch {
                return .failure(error)
            }
        }
        return try outcome.get()
    }

    private func fetchAll(_ urls: [URL]) throws -> [URL: MusicMetadata] {
        let paths = urls.map(\.path)
        let request = NSFetchRequest<CachedMetadata>(entityName: CachedMetadata.entityName)
        request.predicate = NSPredicate(format: "%K IN %@", CachedMetadata.Key.urlPath, paths)
        let context = container.newBackgroundContext()
        let outcome: Result<[URL: MusicMetadata], Error> = context.performAndWait {
            do {
                let records = try context.fetch(request)
                var result: [URL: MusicMetadata] = [:]
                result.reserveCapacity(records.count)
                for record in records {
                    let url = URL(fileURLWithPath: record.urlPath).standardizedFileURL
                    result[url] = MusicMetadata(
                        title: record.title,
                        author: record.author,
                        game: record.game,
                        duration: record.durationSeconds.map { Duration.seconds($0.doubleValue) }
                    )
                }
                return .success(result)
            } catch {
                return .failure(error)
            }
        }
        return try outcome.get()
    }

    private func store(_ metadata: MusicMetadata, for url: URL) throws {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        let outcome: Result<Void, Error> = context.performAndWait {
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
                return .success(())
            } catch {
                return .failure(error)
            }
        }
        try outcome.get()
    }

    private static func normalizedURL(_ url: URL) -> URL {
        url.standardizedFileURL
    }
}

private extension Duration {
    var secondsValue: Double {
        let (seconds, attoseconds) = components
        return Double(seconds) + Double(attoseconds) * 1e-18
    }
}
