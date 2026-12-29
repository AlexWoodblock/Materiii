import BackgroundTasks
import Foundation
import Importing
import Logging

@MainActor
final class BackgroundReindexScheduler {
    private nonisolated static let logger = Logger(label: "BackgroundReindexScheduler")
    private nonisolated static let taskIdentifier = "com.woodblockwithoutco.RetroPlayer.reindex"
    private static let reindexInterval: TimeInterval = 24 * 60 * 60

    private let indexer: MusicLibraryIndexer
    private var workTask: Task<Void, Never>?
    private var didCompleteCurrentTask = false

    init(indexer: MusicLibraryIndexer) {
        self.indexer = indexer
    }

    func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskIdentifier, using: nil) { [weak self] task in
            guard let processingTask = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor [weak self] in
                self?.handle(processingTask)
            }
        }
    }

    func scheduleNext() {
        BGTaskScheduler.shared.getPendingTaskRequests { [weak self] requests in
            let hasPendingRequest = requests.contains { $0.identifier == Self.taskIdentifier }
            guard !hasPendingRequest else {
                Self.logger.debug("Background reindex already scheduled")
                return
            }
            Task { @MainActor [weak self] in
                self?.submitNextRequest()
            }
        }
    }

    private func submitNextRequest() {
        let request = BGProcessingTaskRequest(identifier: Self.taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: Self.reindexInterval)
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false

        do {
            try BGTaskScheduler.shared.submit(request)
            Self.logger.debug("Scheduled next background reindex")
        } catch {
            Self.logger.error("Failed to schedule background reindex", metadata: [
                "error": .string(error.localizedDescription),
            ])
        }
    }

    private func handle(_ task: BGProcessingTask) {
        submitNextRequest()
        didCompleteCurrentTask = false

        let workTask = Task { @MainActor [weak self] in
            let success = await self?.reindex() ?? false
            self?.complete(task, success: success)
        }
        self.workTask = workTask

        task.expirationHandler = { [weak self] in
            Task { @MainActor in
                self?.workTask?.cancel()
                self?.complete(task, success: false)
            }
        }
    }

    private func reindex() async -> Bool {
        do {
            try Task.checkCancellation()
            _ = try await indexer.reindexMissingFiles(dropStaleEntries: true)
            return !Task.isCancelled
        } catch is CancellationError {
            Self.logger.info("Background reindex cancelled")
            return false
        } catch {
            Self.logger.error("Background reindex failed", metadata: [
                "error": .string(error.localizedDescription),
            ])
            return false
        }
    }

    private func complete(_ task: BGProcessingTask, success: Bool) {
        guard !didCompleteCurrentTask else { return }
        didCompleteCurrentTask = true
        workTask = nil
        task.setTaskCompleted(success: success)
    }
}
