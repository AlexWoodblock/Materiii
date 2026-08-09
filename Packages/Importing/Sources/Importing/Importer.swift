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

    public func importFiles(
        urls: [URL],
        to folderName: String
    ) -> AsyncThrowingStream<ImportProgress, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let classifier = ImportFileClassifier(urls: urls)
                    guard !classifier.musicFiles.isEmpty else {
                        throw ImporterError.noSupportedFiles
                    }

                    let targetFolder = self.musicDirectory.appendingPathComponent(folderName)
                    try FileManager.default.createDirectory(at: targetFolder, withIntermediateDirectories: true)

                    let totalCount = classifier.musicFiles.count + classifier.supportFiles.count
                    let (imported, musicSkipped) = try await copyFiles(
                        classifier.musicFiles,
                        to: targetFolder,
                        progressOffset: 0,
                        totalCount: totalCount,
                        continuation: continuation
                    )
                    let (supportImported, supportSkipped) = try await copyFiles(
                        classifier.supportFiles,
                        to: targetFolder,
                        progressOffset: classifier.musicFiles.count,
                        totalCount: totalCount,
                        continuation: continuation
                    )
                    let allImported = imported + supportImported

                    self.startDetachedIndexing(allImported)
                    let skippedCount = musicSkipped + supportSkipped
                    continuation.yield(.done(ImportResult(
                        importedCount: allImported.count,
                        skippedCount: skippedCount
                    )))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }

    public func importFolder(
        _ folderURL: URL,
        as folderName: String? = nil
    ) -> AsyncThrowingStream<ImportProgress, Error> {
        do {
            let values = try folderURL.resourceValues(forKeys: [.isDirectoryKey])
            guard values.isDirectory == true else {
                throw ImporterError.sourceFolderNotFound(folderURL)
            }
            let contents = try FileManager.default.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            let targetName = folderName ?? folderURL.lastPathComponent
            return importFiles(urls: contents, to: targetName)
        } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }
    }

    private func copyFiles(
        _ urls: [URL],
        to targetFolder: URL,
        progressOffset: Int,
        totalCount: Int,
        continuation: AsyncThrowingStream<ImportProgress, Error>.Continuation
    ) async throws -> (imported: [URL], skipped: Int) {
        var imported: [URL] = []
        var skipped = 0
        for (index, url) in urls.enumerated() {
            let destination = targetFolder.appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                skipped += 1
            } else {
                try FileManager.default.copyItem(at: url, to: destination)
                imported.append(destination)
            }
            let progress = Double(progressOffset + index + 1) / Double(totalCount)
            continuation.yield(.importing(progress))
        }
        return (imported, skipped)
    }

    private func startDetachedIndexing(_ files: [URL]) {
        guard !files.isEmpty else { return }
        let cache = metadataCache
        Task {
            try? await cache.performIndexing(files: files)
        }
    }
}
