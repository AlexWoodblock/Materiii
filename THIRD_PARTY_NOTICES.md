# Third-Party Notices

Materiii's original source code is licensed under the GNU General Public
License, version 3 or later (see `LICENSE`). This file lists the third-party
components distributed with the app, their licenses, source locations, and
known local modifications. Full license texts are in [`LICENSES/`](LICENSES/)
and are also displayed in the app's Disclaimers screen.

Materiii is not affiliated with, endorsed by, or sponsored by Nintendo, Sega,
Sony, Yamaha, or any other trademark owner. Game titles, music, and trademarks
belong to their respective owners.

## Component summary

| Component | Version / source snapshot | License | Copyright |
|---|---|---|---|
| libgme (Game Music Emu fork) | 0.6.5; fork commit `94f7d5b7d074f27aae54c474269568634a93cfd3` | LGPL-2.1-or-later | Shay Green and Game Music Emu contributors |
| Nuked OPN2 | Included in libgme (`Ym2612_Nuked.cpp`) | LGPL-2.1-or-later | Alexey Khokholov (Nuke.YKT), 2017 |
| emu2413 | v1.5.9-base (tag `1.5.9`, commit `a2dfc20ff507e4fd075cd325620bcea655e2c1f7`), as modified in libgme 0.6.5 | MIT | Mitsutaka Okazaki |
| OpenPSF | 2.2.0; commit `e4d4d727c509013bef0dcc1f8e8f2d07f6cbc9e0` | GPL-3.0-or-later | kode54, myst6re, and OpenPSF contributors |
| highly_experimental (bundled in OpenPSF) | Included in OpenPSF | GPL-3.0-or-later | Neill Corlett, kode54, and contributors |
| psflib (bundled in OpenPSF) | Included in OpenPSF | MIT | Christopher Snowhill, 2012-2015 |
| OpenBIOS (embedded in OpenPSF) | `openbios-he.bin.zlib` | MIT | PCSX-Redux authors, 2019 |
| swift-log | SwiftPM dependency (workspace lock currently 1.17.2; package locks 1.15.0/1.18.0) | Apache-2.0 | The SwiftLog Project; SwiftNIO attribution in NOTICE |
| swift-atomics | 1.3.1 (`0442cb5a3f98ab802acb777929fdb446bda11a34`) | Apache-2.0 with Swift Runtime Library Exception | Apple Inc. and the Swift project authors |
| ZIPFoundation | 0.9.21 (`e7048f0569f0ba37df26f8357f560b9d25e9a284`) | MIT | Thomas Zoechling, 2017-2026 |

## Details

### libgme (Game Music Emu)

- **Location:** `Packages/MusicPlayer/Sources/CLibgme/gme/`
- **Upstream:** <https://github.com/libgme/game-music-emu> (version 0.6.5)
- **Source used by Materiii:** <https://github.com/AlexWoodblock/game-music-emu>
- **License:** GNU Lesser General Public License, version 2.1 or later
  (`LICENSES/LGPL-2.1-or-later.txt`). Upstream also ships the GPL-2.0 base text
  (`LICENSES/GPL-2.0.txt`).
- **Local modifications:** `blargg_config.h` enables `HAVE_ZLIB_H` for
  compressed VGM support (fork commit `94f7d5b...`, 2026-12-24). The Materiii
  fork is generated from the vendored source by `Scripts/upload-libgme.sh`.
- **Note:** Upstream states that using the MAME YM2612 emulator backend changes
  the library's license to GPL-2.0-or-later. Materiii enables and ships only the
  Nuked OPN2 backend (`VGM_YM2612_NUKED`); unused alternate `Ym2612_MAME.*` and
  `Ym2612_GENS.*` source files were removed from the fork.

### Nuked OPN2

- **Location:** `Packages/MusicPlayer/Sources/CLibgme/gme/Ym2612_Nuked.cpp`
- **Upstream basis:** Nuked OPN2 (Yamaha YM3438 emulator) by Alexey Khokholov
  (Nuke.YKT), integrated into libgme.
- **License:** LGPL-2.1-or-later, as stated in the file header and covered by
  `LICENSES/LGPL-2.1-or-later.txt`.
- **Local modifications:** None known beyond its inclusion in the libgme fork.

### emu2413

- **Location:** `Packages/MusicPlayer/Sources/CLibgme/gme/ext/`
- **Upstream:** <https://github.com/digital-sound-antiques/emu2413>
  (v1.5.9)
- **License:** MIT (`LICENSES/MIT-emu2413.txt`; also
  `CLibgme/gme/ext/LICENSE`). The local license text matches upstream tag
  `1.5.9` verbatim.
- **Local modifications:** The vendored copy is the emu2413 revision shipped
  inside libgme 0.6.5, which includes libgme's own patches relative to the
  upstream `1.5.9` tag (OPLL patch table and small portability/API changes).
- **Note:** Both the upstream `1.5.9` source header and license file use
  different year ranges (`Copyright (C) 2020` in the header, `2001-2019` in
  `LICENSE`); this is an upstream discrepancy, not a local modification.

### OpenPSF

- **Location:** `Packages/OpenPSF/` (SwiftPM target `COpenPSF`)
- **Upstream:** <https://github.com/myst6re/openpsf> (version 2.2.0, commit
  `e4d4d727c509013bef0dcc1f8e8f2d07f6cbc9e0`)
- **License:** GNU General Public License version 3 or later
  (`LICENSES/GPL-3.0-or-later.txt`).
- **Bundled components:**
  - `psflib`: MIT, <https://github.com/kode54/psflib>, copyright
    2012-2015 Christopher Snowhill (`LICENSES/MIT-psflib.txt`).
  - `highly_experimental` core: GPL-3.0-or-later via OpenPSF.
  - `openbios-he`: embedded OpenBIOS PS1 BIOS, MIT, copyright 2019
    PCSX-Redux authors (`LICENSES/MIT-OpenBIOS.txt`).
- **Local modifications:** SwiftPM packaging, source layout adjustments, and a
  generated `openbios_data.inc` from `openbios-he.bin.zlib`. The upstream
  `r3000dis.c`/`r3000dis.h` are excluded from the SwiftPM target (not built by
  upstream CMake either). Materiii exposes only PSF1/minipsf playback; PSF2
  files are not accepted by the app.

### swift-log

- **Location:** SwiftPM dependency `https://github.com/apple/swift-log.git`
- **Version:** resolved by SwiftPM; the current workspace lock uses 1.17.2
  (`c7413d967b97aae67c46452bf7645bdb7b200e8e`), while individual package
  locks resolve 1.15.0/1.18.0. The Apache-2.0 license and NOTICE are identical
  across these versions.
- **License:** Apache-2.0 (`LICENSES/Apache-2.0.txt`)
- **NOTICE:** `LICENSES/swift-log-NOTICE.txt`, including attribution to
  SwiftNIO for derived lock implementation and scripts.
- **Local modifications:** None.

### swift-atomics

- **Location:** SwiftPM dependency `https://github.com/apple/swift-atomics.git`
- **Version:** 1.3.1 (`0442cb5a3f98ab802acb777929fdb446bda11a34`)
- **License:** Apache-2.0 with the Swift Runtime Library Exception
  (`LICENSES/Apache-2.0-with-Swift-Runtime-Library-Exception.txt`).
- **Local modifications:** None.

### ZIPFoundation

- **Location:** SwiftPM dependency `https://github.com/weichsel/ZIPFoundation.git`
- **Version:** 0.9.21 (`e7048f0569f0ba37df26f8357f560b9d25e9a284`)
- **License:** MIT (`LICENSES/MIT-ZIPFoundation.txt`), copyright (c)
  2017-2026 Thomas Zoechling.
- **Local modifications:** None.

## Open-source distribution note

Materiii is distributed under GPL-3.0-or-later and is intended for GitHub
source distribution. Any binary distribution must include corresponding source
for the entire work (including OpenPSF and libgme) and the notices above.
LGPL-2.1+ libgme is linked into the app; the GPL-3.0-or-later source release
and notices satisfy its license terms. The former `CLibaopsf` Audio Overload
SDK/MAME/Highly Experimental source tree has been removed from this release.
See `PUBLISHING.md` for the release checklist.
