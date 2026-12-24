import Foundation

public struct SystemAccentColor: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

public enum SystemAccentPalette {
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
    private static let minipsfExtension = "minipsf"
    private static let psfExtension = "psf"
    private static let psf2Extension = "psf2"

    private static let zxSpectrumSystem = "zx spectrum"
    private static let gameBoySystem = "game boy"
    private static let segaSystem = "sega"
    private static let pcEngineSystem = "pc engine"
    private static let msxSystem = "msx"
    private static let nesSystem = "nes"
    private static let atariSystem = "atari"
    private static let snesSystem = "snes"
    private static let playStationSystem = "playstation"

    private static let hashSeed: UInt32 = 60
    private static let hashMultiplier: UInt32 = 0x9E37_79B1
    private static let hashRotation: UInt32 = 7

    public static let defaultColor = SystemAccentColor(
        red: 0,
        green: 122.0 / 255.0,
        blue: 1
    )

    public static let colors: [SystemAccentColor] = [
        SystemAccentColor(red: 199.0 / 255.0, green: 106.0 / 255.0, blue: 0),
        SystemAccentColor(red: 226.0 / 255.0, green: 61.0 / 255.0, blue: 127.0 / 255.0),
        SystemAccentColor(red: 14.0 / 255.0, green: 138.0 / 255.0, blue: 154.0 / 255.0),
        defaultColor,
        SystemAccentColor(red: 43.0 / 255.0, green: 138.0 / 255.0, blue: 62.0 / 255.0),
        SystemAccentColor(red: 88.0 / 255.0, green: 86.0 / 255.0, blue: 214.0 / 255.0),
        SystemAccentColor(red: 175.0 / 255.0, green: 82.0 / 255.0, blue: 222.0 / 255.0),
        SystemAccentColor(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0),
    ]

    public static func normalizedExtension(for fileExtension: String) -> String {
        let normalized = fileExtension.lowercased()
        switch normalized {
        case minipsfExtension:
            return psfExtension
        case gymExtension,
             vgzExtension:
            return vgmExtension
        default:
            return normalized
        }
    }

    public static func color(forExtension fileExtension: String) -> SystemAccentColor {
        let normalized = normalizedExtension(for: fileExtension)
        guard !normalized.isEmpty else {
            return defaultColor
        }
        return color(forKey: systemKey(forNormalizedExtension: normalized))
    }

    public static func color(forSystem system: String?, fileExtension: String) -> SystemAccentColor {
        if let system, let systemKey = normalizedSystemKey(for: system) {
            return color(forKey: systemKey)
        }
        return color(forExtension: fileExtension)
    }

    public static func color(forPath path: String) -> SystemAccentColor {
        color(forExtension: (path as NSString).pathExtension)
    }

    private static func normalizedSystemKey(for system: String) -> String? {
        let normalized = system
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else {
            return nil
        }

        if normalized.contains("sega")
            || normalized.contains("genesis")
            || normalized.contains("mega drive")
            || normalized.contains("master system")
            || normalized.contains("game gear")
        {
            return segaSystem
        }
        if normalized.contains("playstation")
            || normalized.contains("psx")
            || normalized.contains("ps2")
            || normalized.contains("ps1")
        {
            return playStationSystem
        }
        if normalized.contains("snes")
            || normalized.contains("super nintendo")
            || normalized.contains("super famicom")
        {
            return snesSystem
        }

        switch normalized {
        case "zx spectrum",
             "spectrum":
            return zxSpectrumSystem
        case "game boy",
             "gameboy":
            return gameBoySystem
        case "pc engine",
             "turbografx",
             "turbografx-16",
             "turbografx16":
            return pcEngineSystem
        case "msx",
             "msx2",
             "msx2+":
            return msxSystem
        case "nintendo nes",
             "nes",
             "famicom":
            return nesSystem
        case "atari xl",
             "atari",
             "atari 8-bit":
            return atariSystem
        default:
            return normalized
        }
    }

    private static func systemKey(forNormalizedExtension fileExtension: String) -> String {
        switch fileExtension {
        case ayExtension:
            zxSpectrumSystem
        case gbsExtension:
            gameBoySystem
        case vgmExtension:
            segaSystem
        case hesExtension:
            pcEngineSystem
        case kssExtension:
            msxSystem
        case nsfExtension:
            nesSystem
        case sapExtension:
            atariSystem
        case spcExtension:
            snesSystem
        case psfExtension,
             psf2Extension:
            playStationSystem
        default:
            fileExtension
        }
    }

    private static func color(forKey key: String) -> SystemAccentColor {
        let index = Int(stableHash(key) % UInt32(colors.count))
        return colors[index]
    }

    private static func stableHash(_ value: String) -> UInt32 {
        var hash = hashSeed
        for byte in value.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* hashMultiplier
            hash = (hash << hashRotation) | (hash >> (32 - hashRotation))
        }
        hash ^= hash >> 16
        return hash
    }
}
