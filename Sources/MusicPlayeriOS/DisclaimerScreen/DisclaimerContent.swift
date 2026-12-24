import Foundation

struct DisclaimerComponent: Identifiable, Sendable {
    let id: String
    let name: String
    let copyright: String
    let licenseName: String
    let licenseText: String
    let sourceURL: URL?
}

enum DisclaimerContent {
    private static let libgmeSourceURL = URL(
        string: "https://github.com/AlexWoodblock/game-music-emu-fork"
    )

    static let components: [DisclaimerComponent] = [
        DisclaimerComponent(
            id: "libgme",
            name: "Game Music Emu (libgme)",
            copyright: "Copyright © Shay Green and other Game Music Emu contributors",
            licenseName: String(localized: .disclaimerLicenseLgpl21),
            licenseText: loadLicenseText(named: "lgpl-2.1"),
            sourceURL: libgmeSourceURL
        ),
        DisclaimerComponent(
            id: "nuked-opn2",
            name: "Nuked OPN2",
            copyright: "Copyright © 2017 Alexey Khokholov (Nuke.YKT)",
            licenseName: String(localized: .disclaimerLicenseLgpl21),
            licenseText: loadLicenseText(named: "lgpl-2.1"),
            sourceURL: libgmeSourceURL
        ),
        DisclaimerComponent(
            id: "emu2413",
            name: "emu2413",
            copyright: "Copyright © Mitsutaka Okazaki",
            licenseName: String(localized: .disclaimerLicenseMit),
            licenseText: loadLicenseText(named: "mit-emu2413"),
            sourceURL: nil
        ),
        DisclaimerComponent(
            id: "aopsf",
            name: "Audio Overload SDK (aopsf)",
            copyright: "Copyright © 2007-2008 R. Belmont and Richard Bannister; © 2015 Christopher Snowhill",
            licenseName: String(localized: .disclaimerLicenseBsd3),
            licenseText: loadLicenseText(named: "bsd-3-aopsf"),
            sourceURL: nil
        ),
        DisclaimerComponent(
            id: "mame-psx",
            name: "MAME PSX CPU emulator",
            copyright: "Copyright © 2003 smf",
            licenseName: String(localized: .disclaimerLicenseBsd3),
            licenseText: loadLicenseText(named: "bsd-3-mame-psx"),
            sourceURL: nil
        ),
        DisclaimerComponent(
            id: "swift-log",
            name: "swift-log",
            copyright: "Copyright © 2018, 2019 The SwiftLog Project",
            licenseName: String(localized: .disclaimerLicenseApache2),
            licenseText: loadLicenseText(named: "apache-2.0-swift-log"),
            sourceURL: nil
        ),
        DisclaimerComponent(
            id: "swift-atomics",
            name: "swift-atomics",
            copyright: "Copyright © 2020-2025 Apple Inc. and the Swift project authors",
            licenseName: String(localized: .disclaimerLicenseApache2Exception),
            licenseText: loadLicenseText(named: "apache-2.0-swift-atomics"),
            sourceURL: nil
        ),
        DisclaimerComponent(
            id: "zipfoundation",
            name: "ZIPFoundation",
            copyright: "Copyright © 2017-2026 Thomas Zoechling",
            licenseName: String(localized: .disclaimerLicenseMit),
            licenseText: loadLicenseText(named: "mit-zipfoundation"),
            sourceURL: nil
        ),
    ]

    private static func loadLicenseText(named name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else {
            return ""
        }
        return text
    }
}
