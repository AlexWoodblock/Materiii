import CoreData
import Foundation

public enum MetadataPersistentContainer {
    private static let storeFileName = "MetadataDB.sqlite"
    private static let containerName = "MetadataDB"
    private static let storeDirectoryName = "MetadataDB"

    public static func make() async throws -> NSPersistentContainer {
        let container = NSPersistentContainer(
            name: containerName,
            managedObjectModel: CachedMetadata.makeModel()
        )

        let description = NSPersistentStoreDescription()
        description.type = NSSQLiteStoreType
        description.url = try makeStoreURL()
        container.persistentStoreDescriptions = [description]

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
        return container
    }

    private static func makeStoreURL() throws -> URL {
        let storeDirectory = try makeStoreDirectory()
        return storeDirectory.appendingPathComponent(storeFileName)
    }

    private static func makeStoreDirectory() throws -> URL {
        let fileManager = FileManager.default
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = applicationSupport.appendingPathComponent(storeDirectoryName, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
