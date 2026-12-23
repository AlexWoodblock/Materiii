import Foundation
import Observation

@Observable
final class QueueViewModel {
    private(set) var isShuffled: Bool = false
    private(set) var originalTracks: [QueueTrack] = []
    private var shuffledTracks: [QueueTrack] = []

    var currentTrack: QueueTrack?

    var onStateChange: (() -> Void)?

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

    func updateTrackMetadata(_ tracks: [QueueTrack]) {
        let tracksByURL = Dictionary(uniqueKeysWithValues: tracks.map { ($0.url, $0) })
        originalTracks = originalTracks.map { tracksByURL[$0.url] ?? $0 }
        shuffledTracks = shuffledTracks.map { tracksByURL[$0.url] ?? $0 }
        if let currentTrack {
            self.currentTrack = tracksByURL[currentTrack.url] ?? currentTrack
        }
    }

    func toggleShuffle() {
        isShuffled.toggle()
        if isShuffled {
            shuffledTracks.shuffle()
        }
        onStateChange?()
    }

    func setShuffleEnabled(_ enabled: Bool) {
        isShuffled = enabled
    }

    var shuffledURLPaths: [String] {
        shuffledTracks.map(\.url.path)
    }

    func restoreShuffledOrder(from paths: [String]) {
        let pathToTrack = Dictionary(uniqueKeysWithValues: originalTracks.map { ($0.url.path, $0) })
        shuffledTracks = paths.compactMap { pathToTrack[$0] }
        if shuffledTracks.count == originalTracks.count {
            isShuffled = true
        } else {
            shuffledTracks = originalTracks
            isShuffled = false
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
