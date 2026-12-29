import Core
import Foundation

public final class MusicMetadataLoader {
    private init() {}

    public static func loadMetadata(path: URL, format: MusicFormat) throws -> MusicMetadata {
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
            return try LibgmeDecoder.readMetadata(path: path, sampleRate: sampleRate)
        case .playStation:
            return try OpenPsfDecoder.readMetadata(path: path)
        }
    }
}
