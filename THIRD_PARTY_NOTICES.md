# Third-Party Notices

Materiii's original source code is licensed under the MIT License (see
`LICENSE`). This file lists the third-party components distributed with the
app, their licenses, source locations, and known local modifications. Full
license texts are in [`LICENSES/`](LICENSES/) and are also displayed in the
app's Disclaimers screen.

Materiii is not affiliated with, endorsed by, or sponsored by Nintendo, Sega,
Sony, Yamaha, or any other trademark owner. Game titles, music, and trademarks
belong to their respective owners.

## Component summary

| Component | Version / source snapshot | License | Copyright |
|---|---|---|---|
| libgme (Game Music Emu fork) | 0.6.5; fork commit `94f7d5b7d074f27aae54c474269568634a93cfd3` | LGPL-2.1-or-later | Shay Green and Game Music Emu contributors |
| Nuked OPN2 | Included in libgme (`Ym2612_Nuked.cpp`) | LGPL-2.1-or-later | Alexey Khokholov (Nuke.YKT), 2017 |
| emu2413 | v1.5.9-base (tag `1.5.9`, commit `a2dfc20ff507e4fd075cd325620bcea655e2c1f7`), as modified in libgme 0.6.5 | MIT | Mitsutaka Okazaki |
| Audio Overload SDK (aopsf) | kode54/aopsf `8213121257ec412aa3ba0c5881eb778a76467011`, modified | BSD-3-Clause for files with BSD headers; other files unresolved (see below) | R. Belmont, Richard Bannister (2007-2008); Christopher Snowhill (2015) |
| MAME PSX CPU emulator | `psx.c` by smf, included via aopsf | Unresolved: AOSDK license lists pre-0.172 MAME license; BSD-3 status needs verification (see below) | smf, 2003 |
| swift-log | 1.15.0 (`3ffafb9722d5d918c614feb496c8789a3b59d222`) | Apache-2.0 | The SwiftLog Project; SwiftNIO attribution in NOTICE |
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
  the library's license to GPL-2.0-or-later. Materiii enables the Nuked OPN2
  backend (`VGM_YM2612_NUKED`), not the MAME backend.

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

### Audio Overload SDK (aopsf)

- **Location:** `Packages/MusicPlayer/Sources/CLibaopsf/`
- **Source basis:** <https://gitlab.com/kode54/aopsf> (commit
  `8213121257ec412aa3ba0c5881eb778a76467011`; mirror:
  <https://github.com/derselbst/aopsf>), derived from Audio Overload SDK by
  R. Belmont and Richard Bannister.
- **License:** BSD-3-Clause for the files whose headers state it
  (`eng_psf.c`, `eng_psf2.c`, `psx_hw.c`, `psx_external.h`, `psx_internal.h`,
  and `ao.h`, whose missing header was restored from
  `LICENSES/BSD-3-Clause-AO-SDK.txt`). Other files in this directory have
  unresolved licensing; see "Unresolved license items" below.
- **Local modifications:** Adapted for Materiii's C/iOS build, including type
  and header cleanup, removal of unused Audio Overload interfaces, and
  event-ID bounds fixes in `psx_hw.c` (2026-12-24). `Capsf.c` is Materiii's
  own zlib wrapper, marked MIT, not Audio Overload SDK code.

### MAME PSX CPU emulator

- **Location:** `Packages/MusicPlayer/Sources/CLibaopsf/psx.c` (and related
  `psx.h`, `cpuintrf.h`, `osd_cpu.h`)
- **Upstream:** MAME PSX CPU core written by smf, included through aopsf.
- **License:** Unresolved. The bundled Audio Overload SDK license
  (`nmlgc/aosdk/license.txt`) classifies `psx.c`, `psx.h`, `eng_psf/cpuintrf.h`,
  and `osd_cpu.h` as MAME-licensed, and reproduces the pre-0.172 MAME license
  (`LICENSES/MAME-pre-2016.txt`), which is non-commercial and not OSI open
  source. MAME's 2016 BSD-3 relicensing explicitly applies only from MAME 0.172
  onward. The app currently displays `LICENSES/BSD-3-Clause-MAME-PSX.txt`,
  which must be corrected or the underlying license permission confirmed /
  code replaced before release. See `PUBLISHING.md`.

### Unresolved license items in `CLibaopsf`

- `psx.c`, `psx.h`, `cpuintrf.h`, `osd_cpu.h`: AOSDK license maps these to the
  pre-2016 MAME license above. They need explicit relicensing permission from
  the rights holders or replacement with permissively licensed code.
- `r3000dis.c`, `r3000dis.h`, `spu/emuconfig.h`, `spu/spu.c`, `spu/spu.h`,
  `spu/spucore.c`, `spu/spucore.h`: no license header and not listed in the
  AOSDK license file. These files match the `Highly Experimental` emulation
  core lineage (`kode54/Highly_Experimental`), which publishes no LICENSE
  file; the original Highly Experimental package terms were restrictive, and
  another fork (`myst6re/highly_experimental`) is GPL-3.0. Their license must
  be confirmed or the files removed/replaced before open-source publication.
- Do not publish the repository or any app binary until these items are
  resolved; see `PUBLISHING.md` for options.

### swift-log

- **Location:** SwiftPM dependency `https://github.com/apple/swift-log.git`
- **Version:** 1.15.0 (`3ffafb9722d5d918c614feb496c8789a3b59d222`)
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

## LGPL-2.1 binary distribution note

Materiii statically links libgme. When distributing an app binary (including an
App Store/TestFlight build), the LGPL-2.1 section 6 obligations apply in
addition to the notices above:

- include the libgme copyright notice and a copy of the LGPL text (the app's
  Disclaimers screen and this repository do so);
- make the complete corresponding libgme source available for the exact build
  (the public fork at the recorded commit); and
- provide relinkable object files/build instructions or a written offer valid
  for at least three years, as documented in the release notes.

Release-time compliance materials must be archived alongside each binary
release. See `PUBLISHING.md` for the full checklist.
