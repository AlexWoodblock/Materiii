import Foundation
import Observation

@Observable
final class QueueViewModel {
    private(set) var isShuffled: Bool = false
    private(set) var originalTracks: [QueueTrack] = []
    private var shuffledTracks: [QueueTrack] = []

    var currentTrack: QueueTrack?

    var displayItems: [QueueDisplayItem] {
        let base = isShuffled ? shuffledTracks : originalTracks
        guard !base.isEmpty else { return [] }

        var items: [QueueDisplayItem] = []
        for cycle in 0 ..< 100 {
            for (i, track) in base.enumerated() {
                items.append(.track(track, cycle: cycle, position: i))
            }
            if cycle < 99 {
                items.append(.separator())
            }
        }
        return items
    }

    var currentTrackScrollIndex: Int? {
        guard let currentTrack else { return nil }
        let base = isShuffled ? shuffledTracks : originalTracks
        return base.firstIndex(of: currentTrack)
    }

    private var currentIndex: Int? {
        guard let currentTrack else {
            return nil
        }

        let list = isShuffled ? shuffledTracks : originalTracks
        return list.firstIndex(of: currentTrack)
    }

    init() {}

    func setInitialTracks(_ tracks: [QueueTrack]) {
        originalTracks = tracks
        shuffledTracks = tracks
        isShuffled = false
        currentTrack = tracks.first
    }

    func toggleShuffle() {
        isShuffled.toggle()
        if isShuffled {
            shuffledTracks.shuffle()
        }
    }

    func setShuffleEnabled(_ enabled: Bool) {
        isShuffled = enabled
    }

    func nextTrack() -> QueueTrack? {
        guard let currentIndex else {
            return nil
        }

        let list = isShuffled ? shuffledTracks : originalTracks
        let nextIndex = (currentIndex + 1) % list.count
        return list[nextIndex]
    }

    func previousTrack() -> QueueTrack? {
        guard let currentIndex else {
            return nil
        }

        let list = isShuffled ? shuffledTracks : originalTracks
        let prevIndex = (currentIndex - 1 + list.count) % list.count
        return list[prevIndex]
    }
}
