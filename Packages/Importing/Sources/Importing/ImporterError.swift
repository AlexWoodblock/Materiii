import Foundation

public enum ImporterError: Error {
    case sourceFolderNotFound(URL)
}

extension ImporterError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .sourceFolderNotFound(let url):
            return "Source folder not found at path: \(url.path)"
        }
    }
}