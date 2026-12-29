# Materiii

[![Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/alexwoodblock0127)

Materiii is a game-music player for iOS, built with SwiftUI and UIKit, with
audio engines for libgme formats and PlayStation PSF1/minipsf files (via
OpenPSF; PSF2 is not supported).

## Supported formats

| Extension(s) | System / format | Engine |
|---|---|---|
| `.ay` | ZX Spectrum / Amstrad CPC (AY) | libgme |
| `.gbs` | Nintendo Game Boy (GBS) | libgme |
| `.gym` | Sega Genesis / Mega Drive (GYM) | libgme |
| `.hes` | NEC TurboGrafx-16 / PC Engine (HES) | libgme |
| `.kss` | MSX / Z80 systems (KSS) | libgme |
| `.nsf` | Nintendo NES / Famicom (NSF) | libgme |
| `.sap` | Atari 8-bit (SAP/POKEY) | libgme |
| `.spc` | Super Nintendo / Super Famicom (SPC) | libgme |
| `.vgm`, `.vgz` | Sega VGM (`.vgz` is zlib-compressed) | libgme |
| `.psf`, `.minipsf` | PlayStation PSF1 / miniPSF (OpenBIOS-based) | OpenPSF |

PSF files can reference external `.psflib` libraries; those support files are
imported alongside the track but are not standalone playable files. PSF2,
miniPSF2, and AKAO files are not supported.

## Screenshots

| Dark | Light |
|---|---|
| <img src="Docs/Screenshots/materiii-dark.png" width="320" alt="Materiii dark appearance"> | <img src="Docs/Screenshots/materiii-light.png" width="320" alt="Materiii light appearance"> |

## Requirements

- Xcode 26.2 or later
- iOS 26.0+ / macOS 15.0+ for the package targets
- Homebrew tools:

```bash
brew install xcodegen swiftlint swiftformat lefthook
```

## Setup

```bash
# Generate the Xcode project
xcodegen generate

# Install pre-commit hooks (formatting + linting)
lefthook install
```

Open `Materiii.xcodeproj` and run on an iOS 26+ simulator or device.

Run the PSF decoder test locally:

```bash
xcodebuild test -project Materiii.xcodeproj -scheme Materiii \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:MateriiiTests/PSFDecoderTests
```

## Running on an iOS device

1. Create `Supporting/Signing.xcconfig` from `Supporting/Signing.xcconfig.example`
   and set `DEVELOPMENT_TEAM` to your Apple Developer Team ID. This file is
   gitignored, so each machine keeps its own team.
2. Run `xcodegen generate`.

## Project layout

- `Sources/MusicPlayeriOS/` — iOS app UI and app lifecycle.
- `Packages/Core/` — shared types (`MusicFormat`, system resolvers, images).
- `Packages/Libgme/` — local `CLibgme` SwiftPM package wrapping vendored
  [libgme](https://github.com/AlexWoodblock/game-music-emu) (fork of
  [game-music-emu](https://github.com/libgme/game-music-emu) 0.6.5).
- `Packages/MusicPlayer/` — audio playback engine and Swift decoders.
  - `Packages/MusicPlayer/Sources/MusicPlayer/Psf/OpenPsfDecoder.swift` —
    OpenPSF-backed PSF1/minipsf decoder.
- `Packages/OpenPSF/` — vendored OpenPSF 2.2.0 packaged for SwiftPM.
- `Packages/MetadataDB/` — CoreData metadata cache/resolver.
- `Packages/Importing/` — file importer and archive import.
- `Tests/MateriiiTests/` — XCTest target for the audio engine.

## Licensing

Materiii is licensed under the **GNU General Public License, version 3 or
later** (`LICENSE`). Third-party components remain under their respective
licenses; see [`LICENSES/`](LICENSES/) and
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). Materiii is not affiliated
with, endorsed by, or sponsored by Nintendo, Sega, Sony, Yamaha, or any other
trademark owner. No game ROMs, Sony proprietary BIOS files, or music files are
included; OpenPSF embeds the MIT-licensed OpenBIOS.

See [`CONTRIBUTING.md`](CONTRIBUTING.md) for development guidelines,
[`SECURITY.md`](SECURITY.md) for vulnerability reporting, and
[`THIRD_PARTY_UPDATES.md`](THIRD_PARTY_UPDATES.md) for dependency/license update
procedures.
