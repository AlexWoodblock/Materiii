# Third-Party Source Updates

Keep vendored source, license texts, and the in-app Disclaimers in sync
whenever a dependency is updated.

## OpenPSF (`Packages/OpenPSF`)

1. Fetch the new upstream tag/commit from
   <https://github.com/myst6re/openpsf>.
2. Update `Packages/OpenPSF/Sources/COpenPSF` from the upstream `include/`,
   `src/`, `psflib/`, and `highly_experimental/` trees, keeping the local
   `src/openpsf/openpsf.h` include adjustment for `openpsf_c.h` and the SwiftPM
   package layout.
3. Regenerate `Sources/COpenPSF/generated/openbios_data.inc` from
   `openbios-he/openbios-he.bin.zlib` when it changes.
4. Update `Packages/OpenPSF/README.md` with the new version/commit and any
   local changes.
5. Copy changed license texts to `LICENSES/` and to
   `Sources/MusicPlayeriOS/DisclaimerScreen/Licenses/`; update
   `THIRD_PARTY_NOTICES.md` and `Sources/MusicPlayeriOS/DisclaimerScreen/DisclaimerContent.swift`
   (version, copyright, license name, source URL).
6. Run the iOS build and `PSFDecoderTests`.

## libgme (`Packages/MusicPlayer/Sources/CLibgme/gme`)

1. Update the vendored `gme/` tree and keep local changes marked with author
   and date in the modified files.
2. Update version/copyright notices in `LICENSES/`, `THIRD_PARTY_NOTICES.md`,
   `Packages/MusicPlayer/Sources/CLibgme/README.md`, and the app Disclaimers.
3. Run `Scripts/upload-libgme.sh` to publish the matching fork source and
   license notices to <https://github.com/AlexWoodblock/game-music-emu>.
4. Verify the fork contains the matching `gme/` tree, `license.txt`,
   `license.gpl2.txt`, `NOTICE.md`, `MODIFICATIONS.md`, and commit/tag
   provenance.

## SwiftPM dependencies

1. Resolve the updated package version and commit the resulting
   `Package.resolved`.
2. If the upstream license or NOTICE changed, update `LICENSES/` and the
   corresponding app license resource and Disclaimer entry.

## Final check

Before committing, compare `Sources/MusicPlayeriOS/DisclaimerScreen/Licenses/`
with `LICENSES/` and make sure every component listed in
`THIRD_PARTY_NOTICES.md` has a matching entry in the app's Disclaimers screen.
