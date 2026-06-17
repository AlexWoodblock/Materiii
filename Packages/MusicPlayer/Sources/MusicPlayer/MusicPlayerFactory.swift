import Foundation
import Core

// TODOWDB: fix remote metadata not appearing
public final class MusicPlayerFactory {
    public init() {}

    public func createMusicPlayer(path: URL, format: MusicFormat) async throws -> any MusicPlayer {
        let libgmeFormat: LibgmeMusicFormat
        switch format {
        case .zxSpectrum:   libgmeFormat = .ay
        case .gameBoy:      libgmeFormat = .gbs
        case .segaGenesis:  libgmeFormat = .gym
        case .turbografx:   libgmeFormat = .hes
        case .msx:          libgmeFormat = .kss
        case .nes:          libgmeFormat = .nsf
        case .atari:        libgmeFormat = .sap
        case .superNintendo: libgmeFormat = .spc
        case .masterSystem: libgmeFormat = .vgm
        case .playStation:
            return try LibpsfMusicPlayer(path: path)
        }
        return try LibgmeMusicPlayer(path: path, format: libgmeFormat)
    }
}
