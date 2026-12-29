import Core
import Foundation
import SwiftData

public actor MetadataCache {
    private static let maximumConcurrentResolutions = 4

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

        let results = await Self.resolveMetadata(for: uncached, resolver: resolver)

        try Task.checkCancellation()
        guard !results.isEmpty else { return [] }

        try store(results)
        let indexedURLs = results.map(\.0)
        indexingUpdatesContinuation.yield(indexedURLs)
        return indexedURLs
    }

    public func loadMetadata(for urls: [URL]) async -> [URL: MusicMetadata] {
        let normalized = urls.map(Self.normalizedURL)
        let keys = normalized.map { cacheKey(for: $0) }
        let cached = (try? fetchAll(keys: keys)) ?? [:]

        var results: [URL: MusicMetadata] = [:]
        var uncached: [(original: URL, normalized: URL, key: String)] = []

        for ((originalURL, url), key) in zip(zip(urls, normalized), keys) {
            if let metadata = cached[key] {
                results[originalURL] = metadata
                results[url] = metadata
            } else {
                uncached.append((originalURL, url, key))
            }
        }

        guard !uncached.isEmpty else { return results }

        let resolved = await Self.resolveMetadata(
            for: uncached.map(\.normalized),
            resolver: resolver
        )
        if !resolved.isEmpty {
            try? store(resolved)
            indexingUpdatesContinuation.yield(resolved.map(\.0))
        }

        var resolvedByKey: [String: MusicMetadata] = [:]
        for (url, metadata) in resolved {
            resolvedByKey[cacheKey(for: url)] = metadata
        }
        for item in uncached {
            guard let metadata = resolvedByKey[item.key] else { continue }
            results[item.original] = metadata
            results[item.normalized] = metadata
        }
        return results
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

    @discardableResult
    public func removeStaleMetadata(keeping files: [URL]) throws -> Int {
        let existingKeys = Set(files.map { cacheKey(for: Self.normalizedURL($0)) })
        let context = makeContext()
        let records = try context.fetch(FetchDescriptor<CachedMetadata>())
        var removedCount = 0

        for record in records where !existingKeys.contains(record.urlPath) {
            context.delete(record)
            removedCount += 1
        }

        guard removedCount > 0 else { return 0 }
        try context.save()
        return removedCount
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

    private static func resolveMetadata(
        for urls: [URL],
        resolver: any MetadataResolver
    ) async -> [(URL, MusicMetadata)] {
        await withTaskGroup(of: (URL, MusicMetadata)?.self) { group in
            var nextIndex = 0
            let initialTaskCount = min(maximumConcurrentResolutions, urls.count)

            for _ in 0 ..< initialTaskCount {
                let file = urls[nextIndex]
                nextIndex += 1
                group.addTask {
                    guard !Task.isCancelled, let metadata = try? await resolver.resolveMetadata(at: file) else {
                        return nil
                    }
                    return Task.isCancelled ? nil : (file, metadata)
                }
            }

            var collected: [(URL, MusicMetadata)] = []
            collected.reserveCapacity(urls.count)
            for await result in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                if let result {
                    collected.append(result)
                }
                if nextIndex < urls.count {
                    let file = urls[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        guard !Task.isCancelled, let metadata = try? await resolver.resolveMetadata(at: file) else {
                            return nil
                        }
                        return Task.isCancelled ? nil : (file, metadata)
                    }
                }
            }
            return collected
        }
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
