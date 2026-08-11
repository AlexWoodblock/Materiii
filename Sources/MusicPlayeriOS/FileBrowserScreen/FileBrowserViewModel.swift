import Foundation
import Observation

@Observable
final class FileBrowserViewModel {
    let playerViewModel: PlayerViewModel
    private(set) var folders: [String] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    init(playerViewModel: PlayerViewModel) {
        self.playerViewModel = playerViewModel
    }

    func loadFolders() async {
        isLoading = true
        errorMessage = nil

        do {
            let musicDir = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: false
            )
            .appendingPathComponent("Music", isDirectory: true)

            let contents = try FileManager.default.contentsOfDirectory(
                at: musicDir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )

            folders = contents
                .filter { url in
                    (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                }
                .map(\.lastPathComponent)
                .sorted()
        } catch {
            errorMessage = error.localizedDescription
            folders = []
        }

        isLoading = false
    }
}
