import Foundation
import Observation

@Observable
final class FileBrowserViewModel {
    let playerViewModel: PlayerViewModel

    init(playerViewModel: PlayerViewModel) {
        self.playerViewModel = playerViewModel
    }
}
