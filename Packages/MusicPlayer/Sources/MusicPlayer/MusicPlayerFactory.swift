import Core
import Foundation

public final class MusicPlayerFactory {
    private init() {}

    public static func createMusicPlayer(path: URL, format: MusicFormat) async throws -> any MusicPlayer {
        let sampleRate: Int32 = 44100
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
            return try DecoderMusicPlayer(decoder: LibgmeDecoder(path: path, sampleRate: sampleRate))
        case .playStation:
            return try DecoderMusicPlayer(decoder: OpenPsfDecoder(path: path))
        }
    }
}
