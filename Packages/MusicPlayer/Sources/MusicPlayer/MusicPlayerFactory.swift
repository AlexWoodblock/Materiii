import Foundation
import Core

// TODOWDB: fix remote metadata not appearing
public final class MusicPlayerFactory {
    public init() {}

    public func createMusicPlayer(path: URL, format: MusicFormat) async throws -> any MusicPlayer {
        let sampleRate: Int32 = 44_100
        switch format {
        case .zxSpectrum:
            fallthrough
        case .gameBoy:
            fallthrough
        case .segaGenesis:
            fallthrough
        case .turbografx:
            fallthrough
        case .msx:
            fallthrough
        case .nes:
            fallthrough
        case .atari:
            fallthrough
        case .superNintendo:
            fallthrough
        case .masterSystem:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, sampleRate: sampleRate))
        case .playStation:
            return DecoderMusicPlayer(decoder: try LibpsfDecoder(path: path))
        }
    }
}
