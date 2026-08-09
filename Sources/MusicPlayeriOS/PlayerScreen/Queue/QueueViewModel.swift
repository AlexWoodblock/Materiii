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

    func move(from source: IndexSet, to destination: Int) {
        guard let currentTrack else {
            if isShuffled {
                moveElements(from: source, to: destination, in: &shuffledTracks)
            } else {
                moveElements(from: source, to: destination, in: &originalTracks)
            }
            return
        }

        let underlying = isShuffled ? shuffledTracks : originalTracks
        var visual = [currentTrack] + underlying.filter { $0 != currentTrack }
        moveElements(from: source, to: destination, in: &visual)

        if isShuffled {
            shuffledTracks = Array(visual.dropFirst())
        } else {
            originalTracks = Array(visual.dropFirst())
        }
    }

    private func moveElements(from source: IndexSet, to destination: Int, in array: inout [QueueTrack]) {
        let items = source.sorted().map { array[$0] }
        for offset in source.sorted().reversed() {
            array.remove(at: offset)
        }
        let adjustedDestination = min(destination, array.count)
        for (i, item) in items.enumerated() {
            array.insert(item, at: adjustedDestination + i)
        }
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
