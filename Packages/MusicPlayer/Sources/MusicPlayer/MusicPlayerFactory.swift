import Foundation
import Core

// TODOWDB: fix remote metadata not appearing
public final class MusicPlayerFactory {
    public init() {}

    public func createMusicPlayer(path: URL, format: MusicFormat) async throws -> any MusicPlayer {
        let sampleRate: Int32 = 44_100
        switch format {
        case .zxSpectrum:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .ay, sampleRate: sampleRate))
        case .gameBoy:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .gbs, sampleRate: sampleRate))
        case .segaGenesis:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .gym, sampleRate: sampleRate))
        case .turbografx:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .hes, sampleRate: sampleRate))
        case .msx:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .kss, sampleRate: sampleRate))
        case .nes:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .nsf, sampleRate: sampleRate))
        case .atari:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .sap, sampleRate: sampleRate))
        case .superNintendo:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .spc, sampleRate: sampleRate))
        case .masterSystem:
            return DecoderMusicPlayer(decoder: try LibgmeDecoder(path: path, type: .vgm, sampleRate: sampleRate))
        case .playStation:
            return DecoderMusicPlayer(decoder: try LibpsfDecoder(path: path))
        }
    }
}
