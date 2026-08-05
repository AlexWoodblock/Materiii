import Foundation

public enum ImporterError: Error {
    case sourceFolderNotFound(URL)
}

extension ImporterError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .sourceFolderNotFound(url):
            String(format: String(localized: "error.sourceFolderNotFound"), url.path)
        }
    }
}
