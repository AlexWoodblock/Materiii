import Core
import Foundation
import MetadataDB

public actor Importer {
    private let metadataCache: MetadataCache
    private let musicDirectory: URL

    public init(
        metadataCache: MetadataCache,
        musicDirectory: URL
    ) {
        self.metadataCache = metadataCache
        self.musicDirectory = musicDirectory
    }

    public func importFiles(urls: [URL], to folderName: String) async throws -> ImportResult {
        let targetFolder = musicDirectory.appendingPathComponent(folderName)
        try FileManager.default.createDirectory(at: targetFolder, withIntermediateDirectories: true)

        let supported = urls.filter { SystemTypeResolver.resolve(byPath: $0.path) != nil }
        let imported = try await copySupported(supported, to: targetFolder)
        let skippedCount = urls.count - supported.count

        startDetachedIndexing(imported)
        return ImportResult(importedCount: imported.count, skippedCount: skippedCount)
    }

    public func importFolder(_ folderURL: URL, as folderName: String? = nil) async throws -> ImportResult {
        let values = try folderURL.resourceValues(forKeys: [.isDirectoryKey])
        guard values.isDirectory == true else {
            throw ImporterError.sourceFolderNotFound(folderURL)
        }

        let contents = try FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )

        let supported = contents.filter { SystemTypeResolver.resolve(byPath: $0.path) != nil }
        let targetName = folderName ?? folderURL.lastPathComponent
        let targetFolder = musicDirectory.appendingPathComponent(targetName)
        try FileManager.default.createDirectory(at: targetFolder, withIntermediateDirectories: true)

        let imported = try await copySupported(supported, to: targetFolder)
        let skippedCount = contents.count - supported.count

        startDetachedIndexing(imported)
        return ImportResult(importedCount: imported.count, skippedCount: skippedCount)
    }

    private func copySupported(_ urls: [URL], to targetFolder: URL) async throws -> [URL] {
        try await Task.detached {
            try Self.syncCopySupported(urls, to: targetFolder)
        }.value
    }

    private nonisolated static func syncCopySupported(_ urls: [URL], to targetFolder: URL) throws -> [URL] {
        var imported: [URL] = []
        for url in urls {
            let destination = targetFolder.appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
            imported.append(destination)
        }
        return imported
    }

    private func startDetachedIndexing(_ files: [URL]) {
        guard !files.isEmpty else { return }
        let cache = metadataCache
        Task {
            try? await cache.performIndexing(files: files)
        }
    }
}
