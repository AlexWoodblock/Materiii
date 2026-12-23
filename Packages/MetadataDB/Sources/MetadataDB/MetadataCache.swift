import Core
import Foundation
import SwiftData

public actor MetadataCache {
    private let resolver: any MetadataResolver
    private let modelContainer: ModelContainer
    private let musicDirectory: URL

    public nonisolated let indexingUpdates: AsyncStream<[URL]>
    private nonisolated let indexingUpdatesContinuation: AsyncStream<[URL]>.Continuation

    public init(
        resolver: any MetadataResolver,
        modelContainer: ModelContainer,
        musicDirectory: URL
    ) {
        self.resolver = resolver
        self.modelContainer = modelContainer
        self.musicDirectory = musicDirectory.standardizedFileURL

        let (stream, continuation) = AsyncStream<[URL]>.makeStream(bufferingPolicy: .bufferingNewest(16))
        indexingUpdates = stream
        indexingUpdatesContinuation = continuation
    }

    @discardableResult
    public func performIndexing(files: [URL]) async throws -> [URL] {
        try Task.checkCancellation()

        let normalizedFiles = files.map(Self.normalizedURL)
        let keys = normalizedFiles.map { cacheKey(for: $0) }
        let cached = try existingKeys(keys)
        let uncached = zip(normalizedFiles, keys)
            .filter { !cached.contains($0.1) }
            .map(\.0)

        guard !uncached.isEmpty else { return [] }

        let resolver = resolver
        let results = await withTaskGroup(of: (URL, MusicMetadata)?.self) { group in
            for file in uncached {
                group.addTask {
                    guard !Task.isCancelled else { return nil }
                    guard let metadata = try? await resolver.resolveMetadata(at: file) else {
                        return nil
                    }
                    return Task.isCancelled ? nil : (file, metadata)
                }
            }

            var collected: [(URL, MusicMetadata)] = []
            collected.reserveCapacity(uncached.count)
            for await result in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                if let result {
                    collected.append(result)
                }
            }
            return collected
        }

        try Task.checkCancellation()
        guard !results.isEmpty else { return [] }

        try store(results)
        let indexedURLs = results.map(\.0)
        indexingUpdatesContinuation.yield(indexedURLs)
        return indexedURLs
    }

    public func moveMetadata(from oldURL: URL, to newURL: URL) throws {
        let oldPrefix = cacheKey(for: Self.normalizedURL(oldURL))
        let newPrefix = cacheKey(for: Self.normalizedURL(newURL))
        guard !oldPrefix.isEmpty, !newPrefix.isEmpty else { return }

        let context = makeContext()
        let records = try context.fetch(FetchDescriptor<CachedMetadata>())
        var didChange = false
        for record in records {
            if record.urlPath == oldPrefix {
                record.urlPath = newPrefix
                didChange = true
            } else if record.urlPath.hasPrefix(oldPrefix + "/") {
                let suffix = String(record.urlPath.dropFirst(oldPrefix.count))
                record.urlPath = newPrefix + suffix
                didChange = true
            }
        }
        guard didChange else { return }
        try context.save()
    }

    public func removeMetadata(for urls: [URL]) throws {
        let keys = Array(Set(urls.map { cacheKey(for: Self.normalizedURL($0)) }))
        guard !keys.isEmpty else { return }

        let context = makeContext()
        let descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { keys.contains($0.urlPath) }
        )
        let records = try context.fetch(descriptor)
        guard !records.isEmpty else { return }

        for record in records {
            context.delete(record)
        }
        try context.save()
    }

    public func getMetadata(at url: URL) async throws -> MusicMetadata {
        let normalized = Self.normalizedURL(url)
        let key = cacheKey(for: normalized)
        if let cached = try fetch(key: key) {
            return cached
        }
        let metadata = try await resolver.resolveMetadata(at: normalized)
        try store(metadata, forKey: key)
        return metadata
    }

    public func getMetadata(for urls: [URL]) async throws -> [URL: MusicMetadata] {
        let normalized = urls.map(Self.normalizedURL)
        let keys = normalized.map { cacheKey(for: $0) }
        let cached = try fetchAll(keys: keys)

        var all: [URL: MusicMetadata] = [:]
        var uncached: [URL] = []

        for ((originalURL, url), key) in zip(zip(urls, normalized), keys) {
            let metadata: MusicMetadata
            if let cachedMetadata = cached[key] {
                metadata = cachedMetadata
            } else {
                uncached.append(url)
                metadata = MusicMetadata(
                    title: url.deletingPathExtension().lastPathComponent,
                    author: String(localized: .metadataUnknown),
                    game: nil,
                    system: nil,
                    duration: nil
                )
            }
            all[originalURL] = metadata
            all[url] = metadata
        }

        if !uncached.isEmpty {
            let cache = self
            Task {
                try? await cache.performIndexing(files: uncached)
            }
        }

        return all
    }

    private func makeContext() -> ModelContext {
        ModelContext(modelContainer)
    }

    private func store(_ results: [(URL, MusicMetadata)]) throws {
        guard !results.isEmpty else { return }
        let context = makeContext()
        for (url, metadata) in results {
            let record = CachedMetadata(urlPath: cacheKey(for: url))
            record.title = metadata.title
            record.author = metadata.author
            record.game = metadata.game
            record.system = metadata.system
            record.creationTime = Date()
            record.durationSeconds = metadata.duration?.secondsValue
            context.insert(record)
        }
        try context.save()
    }

    private func existingKeys(_ keys: [String]) throws -> Set<String> {
        let uniqueKeys = Array(Set(keys))
        guard !uniqueKeys.isEmpty else { return [] }
        var descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { uniqueKeys.contains($0.urlPath) }
        )
        descriptor.propertiesToFetch = [\.urlPath]
        let context = makeContext()
        let records = try context.fetch(descriptor)
        return Set(records.map(\.urlPath))
    }

    private func fetch(key: String) throws -> MusicMetadata? {
        var descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { $0.urlPath == key }
        )
        descriptor.fetchLimit = 1
        let context = makeContext()
        let records = try context.fetch(descriptor)
        guard let record = records.first else { return nil }
        return MusicMetadata(
            title: record.title,
            author: record.author,
            game: record.game,
            system: record.system,
            duration: record.durationSeconds.map { Duration.seconds($0) }
        )
    }

    private func fetchAll(keys: [String]) throws -> [String: MusicMetadata] {
        let uniqueKeys = Array(Set(keys))
        guard !uniqueKeys.isEmpty else { return [:] }
        let descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { uniqueKeys.contains($0.urlPath) }
        )
        let context = makeContext()
        let records = try context.fetch(descriptor)
        var result: [String: MusicMetadata] = [:]
        result.reserveCapacity(records.count)
        for record in records {
            result[record.urlPath] = MusicMetadata(
                title: record.title,
                author: record.author,
                game: record.game,
                system: record.system,
                duration: record.durationSeconds.map { Duration.seconds($0) }
            )
        }
        return result
    }

    private func store(_ metadata: MusicMetadata, forKey key: String) throws {
        let context = makeContext()
        let record = CachedMetadata(urlPath: key)
        record.title = metadata.title
        record.author = metadata.author
        record.game = metadata.game
        record.system = metadata.system
        record.creationTime = Date()
        record.durationSeconds = metadata.duration?.secondsValue
        context.insert(record)
        try context.save()
    }

    private func cacheKey(for url: URL) -> String {
        let rootPath = musicDirectory.path
        let path = url.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        if path.hasPrefix(prefix) {
            return String(path.dropFirst(prefix.count))
        }
        return path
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
