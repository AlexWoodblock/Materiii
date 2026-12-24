import Core
import Foundation
import MusicPlayer
import XCTest

final class PSFPlaybackTests: XCTestCase {
    private static let folderName = "Final Fantasy Tactics"
    private static let firstTrackName = "105 Character Making.psf"
    private static let musicDirectoryName = "Music"
    private static let playbackCheckCount = 15
    private static let playbackCheckInterval: Duration = .milliseconds(100)

    func testPlayFinalFantasyTacticsTrack() async throws {
        let trackURL = try Self.trackURL(named: Self.firstTrackName)
        print("[PSFTest] loading \(trackURL.path)")

        let player = try await MusicPlayerFactory().createMusicPlayer(path: trackURL, format: .playStation)
        let metadata = try await player.metadata
        print("[PSFTest] created player, title=\(metadata.title ?? "<nil>")")
        XCTAssertEqual(metadata.title, "Character Making")

        try await player.set(options: [.looping])
        try await player.play()
        print("[PSFTest] playback started")

        for index in 0 ..< Self.playbackCheckCount {
            try await Task.sleep(for: Self.playbackCheckInterval)
            let state = await player.currentPlaybackState
            let duration = await player.currentDuration
            print("[PSFTest] poll \(index) state=\(state) duration=\(duration)")
        }

        let state = await player.currentPlaybackState
        switch state {
        case .playing:
            break
        case .paused,
             .ended:
            XCTFail("Expected track to keep playing, got \(state)")
        }

        await player.pause()
    }

    private static func trackURL(named name: String) throws -> URL {
        let documentsURL = try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: false
        )
        let folderURL = documentsURL
            .appendingPathComponent(musicDirectoryName, isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true)
        let trackURL = folderURL.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: trackURL.path) else {
            throw XCTSkip("Missing device test file at \(trackURL.path)")
        }
        return trackURL
    }
}
