import Foundation

public enum SystemTypeResolver {
    private static let ayExtension = "ay"
    private static let gbsExtension = "gbs"
    private static let gymExtension = "gym"
    private static let hesExtension = "hes"
    private static let kssExtension = "kss"
    private static let nsfExtension = "nsf"
    private static let sapExtension = "sap"
    private static let spcExtension = "spc"
    private static let vgmExtension = "vgm"
    private static let vgzExtension = "vgz"
    private static let psfExtension = "psf"
    private static let minipsfExtension = "minipsf"
    private static let psf2Extension = "psf2"

    public static let supportedExtensions: [String] = [
        ayExtension, gbsExtension, gymExtension, hesExtension, kssExtension,
        nsfExtension, sapExtension, spcExtension, vgmExtension, vgzExtension,
        psfExtension, minipsfExtension, psf2Extension,
    ]

    public static let supportExtensions: Set<String> = ["psflib"]

    public static func isSupportFile(byPath path: String) -> Bool {
        let ext = (path as NSString).pathExtension.lowercased()
        return supportExtensions.contains(ext)
    }

    public static func resolve(byPath path: String) -> MusicFormat? {
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case Self.ayExtension:
            return .zxSpectrum
        case Self.gbsExtension:
            return .gameBoy
        case Self.gymExtension:
            return .segaGenesis
        case Self.hesExtension:
            return .turbografx
        case Self.kssExtension:
            return .msx
        case Self.nsfExtension:
            return .nes
        case Self.sapExtension:
            return .atari
        case Self.spcExtension:
            return .superNintendo
        case Self.vgmExtension,
             Self.vgzExtension:
            return .masterSystem
        case Self.psfExtension,
             Self.minipsfExtension,
             Self.psf2Extension:
            return .playStation
        default:
            return nil
        }
    }
}
