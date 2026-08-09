import Foundation

enum QueueDisplayItem: Identifiable, Equatable {
    case track(QueueTrack, cycle: Int, position: Int)
    case separator(id: String = "separator")

    var id: String {
        switch self {
        case let .track(_, cycle, position):
            "track-\(cycle)-\(position)"
        case let .separator(id):
            id
        }
    }

    var track: QueueTrack? {
        if case let .track(t, _, _) = self {
            t
        } else {
            nil
        }
    }
}
