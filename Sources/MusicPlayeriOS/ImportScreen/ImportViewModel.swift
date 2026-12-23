import Core
import Foundation
import Importing
import Observation

enum ImportState {
    case idle
    case pickingFolderName(defaultName: String, folderURL: URL)
    case pickingDestination(fileURL: URL)
    case importing(progress: Double, currentFile: String)
    case completed(ImportResult)
    case failed(Error)

    var isCompleted: Bool {
        if case .completed = self {
            true
        } else {
            false
        }
    }
}

@Observable
final class ImportViewModel {
    private let importer: Importer

    private(set) var state: ImportState = .idle
    private(set) var isPresented = false
    private(set) var existingFolderNames: [String] = []

    init(importer: Importer) {
        self.importer = importer
    }

    func loadExistingFolders() {
        guard let documentDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            fatalError("Can't find documents directory")
        }

        let musicDir = documentDir.appendingPathComponent(ImportStyles.musicDirectoryName, isDirectory: true)
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: musicDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            existingFolderNames = []
            return
        }
        existingFolderNames = contents
            .filter(\.hasDirectoryPath)
            .map(\.lastPathComponent)
    }

    func show() {
        state = .idle
        isPresented = true
    }

    func hide() {
        isPresented = false
        state = .idle
    }

    func startFolderImport(folderURL: URL) {
        state = .pickingFolderName(defaultName: folderURL.lastPathComponent, folderURL: folderURL)
    }

    func confirmFolderImport(name: String, folderURL: URL) {
        state = .importing(progress: 0, currentFile: name)
        Task {
            do {
                for try await progress in await importer.importFolder(folderURL, as: name) {
                    if case let .importing(value) = progress {
                        self.state = .importing(progress: value, currentFile: name)
                    }
                    if case let .done(result) = progress {
                        self.state = .completed(result)
                        return
                    }
                }
            } catch {
                self.state = .failed(error)
            }
        }
    }

    func startFileImport(fileURLs: [URL]) {
        guard let first = fileURLs.first else { return }
        if fileURLs.count == 1 {
            state = .pickingDestination(fileURL: first)
        } else {
            state = .pickingFolderName(defaultName: String(localized: .importDefaultFolderName), folderURL: first)
        }
    }

    func startZipImport(_ zipURLs: [URL]) {
        guard !zipURLs.isEmpty else { return }
        if case .importing = state {
            return
        }

        state = .importing(progress: 0, currentFile: zipURLs[0].lastPathComponent)
        Task {
            let scopedURLs = zipURLs.filter { $0.startAccessingSecurityScopedResource() }
            defer {
                scopedURLs.forEach { $0.stopAccessingSecurityScopedResource() }
            }

            do {
                var totalImported = 0
                for (index, zipURL) in zipURLs.enumerated() {
                    let folderName = zipURL.deletingPathExtension().lastPathComponent
                    for try await progress in await importer.importZip(zipURL, as: folderName) {
                        switch progress {
                        case let .importing(value):
                            let overall = (Double(index) + value) / Double(zipURLs.count)
                            self.state = .importing(progress: overall, currentFile: folderName)
                        case let .done(result):
                            totalImported += result.importedCount
                        }
                    }
                }
                self.state = .completed(ImportResult(importedCount: totalImported, skippedCount: 0))
            } catch {
                self.state = .failed(error)
            }
        }
    }

    func confirmFileImport(urls: [URL], to folderName: String) {
        state = .importing(progress: 0, currentFile: folderName)
        Task {
            do {
                for try await progress in await importer.importFiles(urls: urls, to: folderName) {
                    if case let .importing(value) = progress {
                        self.state = .importing(progress: value, currentFile: folderName)
                    }
                    if case let .done(result) = progress {
                        self.state = .completed(result)
                        return
                    }
                }
            } catch {
                self.state = .failed(error)
            }
        }
    }

    #if DEBUG
    func startTestImport() {
        guard let resourceUrl = Bundle.main.resourceURL else { return }
        confirmFolderImport(name: "test_import", folderURL: resourceUrl)
    }
    #endif
}
