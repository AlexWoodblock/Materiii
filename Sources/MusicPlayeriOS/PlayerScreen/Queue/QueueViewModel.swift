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

        return index(of: currentTrack)
    }

    func index(of track: QueueTrack) -> Int? {
        let list = isShuffled ? shuffledTracks : originalTracks
        return list.firstIndex(of: track)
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

    @discardableResult
    func removeTracks(with urls: [URL]) -> Bool {
        let removedURLs = Set(urls)
        let activeList = isShuffled ? shuffledTracks : originalTracks
        let currentIndex = currentTrack.flatMap { activeList.firstIndex(of: $0) }
        let wasCurrentRemoved = currentTrack.map { removedURLs.contains($0.url) } ?? false

        originalTracks.removeAll { removedURLs.contains($0.url) }
        shuffledTracks.removeAll { removedURLs.contains($0.url) }

        if wasCurrentRemoved {
            let remaining = isShuffled ? shuffledTracks : originalTracks
            if remaining.isEmpty {
                currentTrack = nil
            } else {
                let nextIndex = min(currentIndex ?? 0, remaining.count - 1)
                currentTrack = remaining[nextIndex]
            }
        }

        onStateChange?()
        return wasCurrentRemoved
    }

    func moveTracks(urlMapping: [URL: URL]) {
        guard !urlMapping.isEmpty else { return }
        let movedTrack: (QueueTrack) -> QueueTrack = { track in
            guard let newURL = urlMapping[track.url] else { return track }
            return QueueTrack(url: newURL, title: track.title, author: track.author)
        }
        originalTracks = originalTracks.map(movedTrack)
        shuffledTracks = shuffledTracks.map(movedTrack)
        if let currentTrack {
            self.currentTrack = movedTrack(currentTrack)
        }
        onStateChange?()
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
        onStateChange?()
    }

    var shuffledURLPaths: [String] {
        shuffledTracks.map(\.url.path)
    }

    func restoreShuffledOrder(from paths: [String]) {
        let pathToTrack = Dictionary(uniqueKeysWithValues: originalTracks.map { ($0.url.path, $0) })
        let fileNameToTrack = Dictionary(uniqueKeysWithValues: originalTracks.map { ($0.url.lastPathComponent, $0) })
        var restored: [QueueTrack] = []
        var seenPaths = Set<String>()
        for savedPath in paths {
            let fileName = URL(fileURLWithPath: savedPath).lastPathComponent
            guard let track = pathToTrack[savedPath] ?? fileNameToTrack[fileName],
                  !seenPaths.contains(track.url.path)
            else {
                continue
            }
            restored.append(track)
            seenPaths.insert(track.url.path)
        }

        guard !restored.isEmpty else {
            shuffledTracks = originalTracks
            isShuffled = false
            return
        }

        for track in originalTracks where !seenPaths.contains(track.url.path) {
            restored.append(track)
        }
        shuffledTracks = restored
        isShuffled = true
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
