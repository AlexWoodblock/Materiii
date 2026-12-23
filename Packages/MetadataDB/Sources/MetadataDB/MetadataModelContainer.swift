import Foundation
import SwiftData

public enum MetadataModelContainer {
    private static let storeFileName = "MetadataDB-v2.sqlite"
    private static let storeDirectoryName = "MetadataDB"

    public static func make() throws -> ModelContainer {
        let url = try makeStoreURL()
        let config = ModelConfiguration(url: url, allowsSave: true)
        return try ModelContainer(for: CachedMetadata.self, configurations: config)
    }

    private static func makeStoreURL() throws -> URL {
        let fileManager = FileManager.default
        let applicationSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = applicationSupport.appendingPathComponent(storeDirectoryName, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(storeFileName)
    }
}
