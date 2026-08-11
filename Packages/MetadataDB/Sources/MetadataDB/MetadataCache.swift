import Core
import Foundation
import SwiftData

public actor MetadataCache {
    private let resolver: any MetadataResolver
    private let modelContainer: ModelContainer

    public init(resolver: any MetadataResolver, modelContainer: ModelContainer) {
        self.resolver = resolver
        self.modelContainer = modelContainer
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
                        author: String(localized: "metadata.unknown", bundle: .module),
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

    private func makeContext() -> ModelContext {
        ModelContext(modelContainer)
    }

    private func store(_ results: [(URL, MusicMetadata)]) throws {
        guard !results.isEmpty else { return }
        let context = makeContext()
        for (url, metadata) in results {
            let record = CachedMetadata(urlPath: url.path)
            record.title = metadata.title
            record.author = metadata.author
            record.game = metadata.game
            record.creationTime = Date()
            record.durationSeconds = metadata.duration?.secondsValue
            context.insert(record)
        }
        try context.save()
    }

    private func existingURLs(_ urls: [URL]) throws -> Set<URL> {
        let paths = urls.map(\.path)
        var descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { paths.contains($0.urlPath) }
        )
        descriptor.propertiesToFetch = [\.urlPath]
        let context = makeContext()
        let records = try context.fetch(descriptor)
        return Set(records.compactMap { URL(fileURLWithPath: $0.urlPath).standardizedFileURL })
    }

    private func fetch(_ url: URL) throws -> MusicMetadata? {
        var descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { $0.urlPath == url.path }
        )
        descriptor.fetchLimit = 1
        let context = makeContext()
        let records = try context.fetch(descriptor)
        guard let record = records.first else { return nil }
        return MusicMetadata(
            title: record.title,
            author: record.author,
            game: record.game,
            duration: record.durationSeconds.map { Duration.seconds($0) }
        )
    }

    private func fetchAll(_ urls: [URL]) throws -> [URL: MusicMetadata] {
        let paths = urls.map(\.path)
        let descriptor = FetchDescriptor<CachedMetadata>(
            predicate: #Predicate { paths.contains($0.urlPath) }
        )
        let context = makeContext()
        let records = try context.fetch(descriptor)
        var result: [URL: MusicMetadata] = [:]
        result.reserveCapacity(records.count)
        for record in records {
            let url = URL(fileURLWithPath: record.urlPath).standardizedFileURL
            result[url] = MusicMetadata(
                title: record.title,
                author: record.author,
                game: record.game,
                duration: record.durationSeconds.map { Duration.seconds($0) }
            )
        }
        return result
    }

    private func store(_ metadata: MusicMetadata, for url: URL) throws {
        let context = makeContext()
        let record = CachedMetadata(urlPath: url.path)
        record.title = metadata.title
        record.author = metadata.author
        record.game = metadata.game
        record.creationTime = Date()
        record.durationSeconds = metadata.duration?.secondsValue
        context.insert(record)
        try context.save()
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
