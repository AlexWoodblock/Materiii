import Foundation

public enum ImporterError: Error, LocalizedError {
    case sourceFolderNotFound(URL)
    case noSupportedFiles

    public var errorDescription: String? {
        switch self {
        case let .sourceFolderNotFound(url):
            String(format: String(localized: "error.sourceFolderNotFound", bundle: .module), url.path)
        case .noSupportedFiles:
            String(localized: "error.noSupportedFiles", bundle: .module)
        }
    }
}
