import Core
import Foundation
import Logging
import MetadataDB

public actor Importer {
    private let metadataCache: MetadataCache
    private let musicDirectory: URL
    private static let logger = Logger(label: "Importer")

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
        Self.logger.debug("Starting file import: \(urls.count) URLs, target folder: \(folderName)")
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let classifier = ImportFileClassifier(urls: urls)
                    guard !classifier.musicFiles.isEmpty else {
                        Self.logger.warning("No supported music files found in \(urls.count) URLs")
                        throw ImporterError.noSupportedFiles
                    }

                    let targetFolder = self.musicDirectory.appendingPathComponent(folderName)
                    try FileManager.default.createDirectory(at: targetFolder, withIntermediateDirectories: true)

                    let totalCount = classifier.musicFiles.count + classifier.supportFiles.count
                    Self.logger.debug("Copying \(classifier.musicFiles.count) music files...")
                    let imported = try await copyFiles(
                        classifier.musicFiles,
                        to: targetFolder,
                        progressOffset: 0,
                        totalCount: totalCount,
                        continuation: continuation
                    )
                    Self.logger.debug("Copying \(classifier.supportFiles.count) support files...")
                    let supportImported = try await copyFiles(
                        classifier.supportFiles,
                        to: targetFolder,
                        progressOffset: classifier.musicFiles.count,
                        totalCount: totalCount,
                        continuation: continuation
                    )
                    let allImported = imported + supportImported

                    Self.logger.debug("Import complete: \(allImported.count) imported")
                    self.startDetachedIndexing(allImported)
                    continuation.yield(.done(ImportResult(
                        importedCount: allImported.count,
                        skippedCount: 0
                    )))
                    continuation.finish()
                } catch {
                    Self.logger.error("Import failed: \(error.localizedDescription)")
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
        Self.logger
            .debug("Starting folder import: \(folderURL.path), name: \(folderName ?? folderURL.lastPathComponent)")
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
            Self.logger.error("Folder import failed: \(error.localizedDescription)")
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }
    }

    private func copyFiles(
        _ urls: [URL],
        to targetFolder: URL,
        progressOffset: Int,
        totalCount: Int,
        continuation: AsyncThrowingStream<ImportProgress, Error>.Continuation
    ) async throws -> [URL] {
        var imported: [URL] = []
        for (index, url) in urls.enumerated() {
            let destination = targetFolder.appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                Self.logger.debug("Removing existing file: \(url.lastPathComponent)")
                try FileManager.default.removeItem(at: destination)
            }
            Self.logger.debug("Copying: \(url.lastPathComponent) -> \(destination.path)")
            try FileManager.default.copyItem(at: url, to: destination)
            imported.append(destination)
            let progress = Double(progressOffset + index + 1) / Double(totalCount)
            continuation.yield(.importing(progress))
        }
        Self.logger.debug("Batch done: \(imported.count) imported")
        return imported
    }

    private func startDetachedIndexing(_ files: [URL]) {
        Self.logger.debug("Starting detached indexing for \(files.count) files")
        guard !files.isEmpty else { return }
        let cache = metadataCache
        Task {
            Self.logger.debug("Running indexing...")
            _ = try? await cache.performIndexing(files: files)
            Self.logger.debug("Indexing complete")
        }
    }
}
