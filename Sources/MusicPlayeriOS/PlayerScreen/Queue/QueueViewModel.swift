import Foundation
import Observation

// TODOWDB: add paddings
// TODOWDB: make them draggable
// TODOWDB: make separation more clear
// TODOWDB: make sure we switch to next track once previous one ends
// TODOWDB: fix grey queue icon
@Observable
final class QueueViewModel {
    private(set) var isShuffled: Bool = false
    private(set) var originalTracks: [QueueTrack] = []
    private var shuffledTracks: [QueueTrack] = []
    
    private var tracksWithoutCurrent: [QueueTrack] {
        let tracks = isShuffled ? shuffledTracks : originalTracks
        
        return tracks.filter { $0 != currentTrack }
    }
    
    var currentTrack: QueueTrack?
    
    var tracks: [QueueTrack] {
        guard let currentTrack = currentTrack else {
            return originalTracks
        }

        
        return [currentTrack] + tracksWithoutCurrent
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
        let adjustedSource = IndexSet(source.map { $0 - 1 })
        let adjustedDestination = destination - 1
        if isShuffled {
            shuffledTracks.move(fromOffsets: adjustedSource, toOffset: adjustedDestination)
        } else {
            originalTracks.move(fromOffsets: adjustedSource, toOffset: adjustedDestination)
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
