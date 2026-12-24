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
    private static let minipsfExtension = "minipsf"
    private static let psfExtension = "psf"
    private static let gymExtension = "gym"
    private static let vgmExtension = "vgm"
    private static let vgzExtension = "vgz"
    private static let hashSeed: UInt32 = 660
    private static let hashMultiplier: UInt32 = 0x9E37_79B1
    private static let hashRotation: UInt32 = 7

    public static let defaultColor = SystemAccentColor(
        red: 0,
        green: 122.0 / 255.0,
        blue: 1
    )

    /// Palette order matches the stable hash indices of the supported extensions.
    public static let colors: [SystemAccentColor] = [
        SystemAccentColor(red: 88.0 / 255.0, green: 86.0 / 255.0, blue: 214.0 / 255.0),
        SystemAccentColor(red: 175.0 / 255.0, green: 82.0 / 255.0, blue: 222.0 / 255.0),
        SystemAccentColor(red: 226.0 / 255.0, green: 61.0 / 255.0, blue: 127.0 / 255.0),
        SystemAccentColor(red: 199.0 / 255.0, green: 106.0 / 255.0, blue: 0),
        SystemAccentColor(red: 14.0 / 255.0, green: 138.0 / 255.0, blue: 154.0 / 255.0),
        SystemAccentColor(red: 43.0 / 255.0, green: 138.0 / 255.0, blue: 62.0 / 255.0),
        SystemAccentColor(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0),
        defaultColor,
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
        let index = Int(stableHash(normalized) % UInt32(colors.count))
        return colors[index]
    }

    public static func color(forPath path: String) -> SystemAccentColor {
        color(forExtension: (path as NSString).pathExtension)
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
