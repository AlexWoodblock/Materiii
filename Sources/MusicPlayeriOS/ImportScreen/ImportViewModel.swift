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
    private static let minimumImportDisplaySeconds: TimeInterval = 1
    private static let progressTickInterval: Duration = .milliseconds(16)

    #if DEBUG
    private static let debugSlowImportDuration: TimeInterval = 8
    private static let debugSlowImportTickInterval: Duration = .milliseconds(16)
    private static let debugSlowImportCompletionDelay: Duration = .milliseconds(500)
    #endif

    private let importer: Importer

    private(set) var state: ImportState = .idle
    private(set) var isPresented = false
    private(set) var existingFolderNames: [String] = []

    private var importStartDate: Date?
    private var importTickerTask: Task<Void, Never>?
    #if DEBUG
    private var debugImportTask: Task<Void, Never>?
    #endif
    private var importID = 0
    private var actualProgress: Double = 0
    private var currentImportFile = ""
    private var pendingFinalState: ImportState?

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
        importTickerTask?.cancel()
        importTickerTask = nil
        #if DEBUG
        debugImportTask?.cancel()
        debugImportTask = nil
        #endif
        importID += 1
        importStartDate = nil
        pendingFinalState = nil
        isPresented = false
        state = .idle
    }

    #if DEBUG
    func runImportAnimationSlowly() {
        debugImportTask?.cancel()
        importTickerTask?.cancel()
        importTickerTask = nil
        importID += 1
        let id = importID
        let currentFile = String(localized: .debugImportAnimationFileName)
        state = .importing(progress: 0, currentFile: currentFile)

        debugImportTask = Task { [weak self] in
            let startDate = Date()
            while !Task.isCancelled {
                guard let self, importID == id else { return }
                let elapsed = Date().timeIntervalSince(startDate)
                let progress = min(elapsed / Self.debugSlowImportDuration, 1)
                state = .importing(progress: progress, currentFile: currentFile)
                if progress >= 1 {
                    try? await Task.sleep(for: Self.debugSlowImportCompletionDelay)
                    guard importID == id else { return }
                    state = .idle
                    return
                }
                try? await Task.sleep(for: Self.debugSlowImportTickInterval)
            }
        }
    }
    #endif

    func startFolderImport(folderURL: URL) {
        state = .pickingFolderName(defaultName: folderURL.lastPathComponent, folderURL: folderURL)
    }

    func confirmFolderImport(name: String, folderURL: URL) {
        let id = beginImport(currentFile: name)
        Task {
            do {
                for try await progress in await importer.importFolder(folderURL, as: name) {
                    switch progress {
                    case let .importing(value):
                        self.updateImportProgress(actual: value, currentFile: name, id: id)
                    case let .done(result):
                        self.finishImport(with: .completed(result), id: id)
                        return
                    }
                }
            } catch {
                self.finishImport(with: .failed(error), id: id)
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

        let id = beginImport(currentFile: zipURLs[0].lastPathComponent)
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
                            self.updateImportProgress(actual: overall, currentFile: folderName, id: id)
                        case let .done(result):
                            totalImported += result.importedCount
                        }
                    }
                }
                self.finishImport(
                    with: .completed(ImportResult(importedCount: totalImported, skippedCount: 0)),
                    id: id
                )
            } catch {
                self.finishImport(with: .failed(error), id: id)
            }
        }
    }

    func confirmFileImport(urls: [URL], to folderName: String) {
        let id = beginImport(currentFile: folderName)
        Task {
            do {
                for try await progress in await importer.importFiles(urls: urls, to: folderName) {
                    switch progress {
                    case let .importing(value):
                        self.updateImportProgress(actual: value, currentFile: folderName, id: id)
                    case let .done(result):
                        self.finishImport(with: .completed(result), id: id)
                        return
                    }
                }
            } catch {
                self.finishImport(with: .failed(error), id: id)
            }
        }
    }

    @discardableResult
    private func beginImport(currentFile: String) -> Int {
        importTickerTask?.cancel()
        #if DEBUG
        debugImportTask?.cancel()
        debugImportTask = nil
        #endif
        importID += 1
        let id = importID
        importStartDate = Date()
        actualProgress = 0
        currentImportFile = currentFile
        pendingFinalState = nil
        state = .importing(progress: 0, currentFile: currentFile)
        importTickerTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, importID == id else { return }
                let elapsed = elapsedImportSeconds()
                updateDisplayedProgress(elapsed: elapsed, id: id)
                if elapsed >= Self.minimumImportDisplaySeconds {
                    completePendingImportIfNeeded(id: id)
                    return
                }
                try? await Task.sleep(for: Self.progressTickInterval)
            }
        }
        return id
    }

    private func updateImportProgress(actual: Double, currentFile: String, id: Int) {
        guard id == importID else { return }
        actualProgress = actual
        currentImportFile = currentFile
        state = .importing(
            progress: min(actual, elapsedImportSeconds()),
            currentFile: currentFile
        )
    }

    private func finishImport(with finalState: ImportState, id: Int) {
        guard id == importID else { return }
        if case .completed = finalState {
            actualProgress = 1
        }
        let elapsed = elapsedImportSeconds()
        if elapsed >= Self.minimumImportDisplaySeconds {
            importTickerTask?.cancel()
            importTickerTask = nil
            state = finalState
        } else {
            pendingFinalState = finalState
        }
    }

    private func updateDisplayedProgress(elapsed: TimeInterval, id: Int) {
        guard id == importID else { return }
        let displayedProgress = min(actualProgress, max(0, elapsed))
        state = .importing(progress: displayedProgress, currentFile: currentImportFile)
    }

    private func completePendingImportIfNeeded(id: Int) {
        guard id == importID, let pendingFinalState else { return }
        self.pendingFinalState = nil
        state = pendingFinalState
    }

    private func elapsedImportSeconds() -> TimeInterval {
        guard let importStartDate else { return 0 }
        return max(0, Date().timeIntervalSince(importStartDate))
    }
}
