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
    private static let materiiiSourceURL = URL(
        string: "https://github.com/AlexWoodblock/Materiii"
    )
    private static let libgmeSourceURL = URL(
        string: "https://github.com/AlexWoodblock/game-music-emu"
    )
    private static let emu2413SourceURL = URL(
        string: "https://github.com/digital-sound-antiques/emu2413"
    )
    private static let openpsfSourceURL = URL(
        string: "https://github.com/myst6re/openpsf"
    )
    private static let psflibSourceURL = URL(
        string: "https://github.com/kode54/psflib"
    )
    private static let openbiosSourceURL = URL(
        string: "https://github.com/pcsx-redux/nugget"
    )
    private static let swiftLogSourceURL = URL(
        string: "https://github.com/apple/swift-log"
    )
    private static let swiftAtomicsSourceURL = URL(
        string: "https://github.com/apple/swift-atomics"
    )
    private static let zipFoundationSourceURL = URL(
        string: "https://github.com/weichsel/ZIPFoundation"
    )

    static let components: [DisclaimerComponent] = [
        DisclaimerComponent(
            id: "materiii",
            name: "Materiii",
            copyright: "Copyright © 2026 Aleksandr Leontev",
            licenseName: String(localized: .disclaimerLicenseGpl3),
            licenseText: loadLicenseText(named: "gpl-3.0"),
            sourceURL: materiiiSourceURL
        ),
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
            sourceURL: emu2413SourceURL
        ),
        DisclaimerComponent(
            id: "openpsf",
            name: "OpenPSF",
            copyright: "Copyright © kode54, myst6re, and OpenPSF contributors",
            licenseName: String(localized: .disclaimerLicenseGpl3),
            licenseText: loadLicenseText(named: "gpl-3.0"),
            sourceURL: openpsfSourceURL
        ),
        DisclaimerComponent(
            id: "psflib",
            name: "psflib",
            copyright: "Copyright © 2012-2015 Christopher Snowhill",
            licenseName: String(localized: .disclaimerLicenseMit),
            licenseText: loadLicenseText(named: "mit-psflib"),
            sourceURL: psflibSourceURL
        ),
        DisclaimerComponent(
            id: "openbios",
            name: "OpenBIOS",
            copyright: "Copyright © 2019 PCSX-Redux authors",
            licenseName: String(localized: .disclaimerLicenseMit),
            licenseText: loadLicenseText(named: "mit-openbios"),
            sourceURL: openbiosSourceURL
        ),
        DisclaimerComponent(
            id: "swift-log",
            name: "swift-log",
            copyright: "Copyright © 2018, 2019 The SwiftLog Project",
            licenseName: String(localized: .disclaimerLicenseApache2),
            licenseText: loadLicenseText(named: "apache-2.0-swift-log"),
            sourceURL: swiftLogSourceURL
        ),
        DisclaimerComponent(
            id: "swift-atomics",
            name: "swift-atomics",
            copyright: "Copyright © 2020-2025 Apple Inc. and the Swift project authors",
            licenseName: String(localized: .disclaimerLicenseApache2Exception),
            licenseText: loadLicenseText(named: "apache-2.0-swift-atomics"),
            sourceURL: swiftAtomicsSourceURL
        ),
        DisclaimerComponent(
            id: "zipfoundation",
            name: "ZIPFoundation",
            copyright: "Copyright © 2017-2026 Thomas Zoechling",
            licenseName: String(localized: .disclaimerLicenseMit),
            licenseText: loadLicenseText(named: "mit-zipfoundation"),
            sourceURL: zipFoundationSourceURL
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
