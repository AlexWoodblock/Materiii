import Foundation

public enum ImporterError: Error, LocalizedError {
    case sourceFolderNotFound(URL)
    case noSupportedFiles

    public var errorDescription: String? {
        switch self {
        case let .sourceFolderNotFound(url):
            String(localized: .errorSourceFolderNotFound(url.path))
        case .noSupportedFiles:
            String(localized: .errorNoSupportedFiles)
        }
    }
}
