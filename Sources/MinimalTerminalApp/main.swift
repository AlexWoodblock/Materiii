import Darwin
import Foundation
import MusicPlayer
import Core

let arguments = CommandLine.arguments

guard arguments.count == 2 else {
    print("Usage: \(arguments[0]) <argument>")
    exit(1)
}

let path = URL(fileURLWithPath: arguments[1])

guard let format = SystemTypeResolver.resolve(byPath: path.path) else {
    print("Error: Unsupported file format")
    exit(1)
}

let loadTask = Task {
    try await MusicPlayerFactory().createMusicPlayer(
        path: path,
        format: format
    )
}

guard case .success(let player) = await loadTask.result else {
    print("Failed to load player!")
    exit(1)
}

Task {
    for await state in player.playbackStates {
        print("Playback state: \(state)")
    }
}

Task {
    for await duration in player.playbackDuration {
        print("Playback duration: \(duration)")
        print("Exposed playback duration: \(await player.currentDuration)")
    }
}

let metadata = try await player.getMetadata()
print("Track metadata: \(metadata)")

try await player.play()

// Disable looping - for now
try await player.set(options: [])

var shouldPause = true

while (await player.currentPlaybackState) != .ended {
    // Keep pausing and un-pausing to test the play / pause behavior
    try await Task.sleep(for: .seconds(5))

    if (await player.currentPlaybackState) == .paused {
        continue
    }

    if shouldPause {
        await player.pause()
    } else {
        try await player.play()
    }
}
