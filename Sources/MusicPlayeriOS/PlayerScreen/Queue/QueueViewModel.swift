import Foundation
import Observation

@Observable
final class QueueViewModel {
    private(set) var isShuffled: Bool = false
    private(set) var originalTracks: [QueueTrack] = []
    private var shuffledTracks: [QueueTrack] = []

    var currentTrack: QueueTrack?

    var tracks: [QueueTrack] {
        guard let currentTrack = currentTrack else {
            return originalTracks
        }

        return [currentTrack] + (isShuffled ? shuffledTracks : originalTracks).filter { $0 != currentTrack }
    }

    private var currentIndex: Int? {
        guard let currentTrack = currentTrack else {
            return nil
        }

        guard let index = tracks.firstIndex(of: currentTrack) else {
            return nil
        }

        return index
    }

    init(tracks: [QueueTrack]) {
        self.originalTracks = tracks
        self.currentTrack = tracks.first
        self.shuffledTracks = tracks
    }

    func toggleShuffle() {
        isShuffled.toggle()
        if isShuffled {
            shuffledTracks.shuffle()
        }
    }

    func move(from source: IndexSet, to destination: Int) {
        guard let currentTrack = currentTrack else {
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
        guard let currentIndex = currentIndex else {
            return nil
        }

        let nextIndex = (currentIndex + 1) % tracks.count
        return tracks[nextIndex]
    }

    func previousTrack() -> QueueTrack? {
        guard let currentIndex = currentIndex else {
            return nil
        }


        let prevIndex = (currentIndex - 1 + tracks.count) % tracks.count
        return tracks[prevIndex]
    }
}