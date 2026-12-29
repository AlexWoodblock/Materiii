# OpenPSF

Vendored source copy of [OpenPSF](https://github.com/myst6re/openpsf) for
Materiii, packaged as the `COpenPSF` SwiftPM target.

- Upstream version: 2.2.0
- Upstream commit: `e4d4d727c509013bef0dcc1f8e8f2d07f6cbc9e0` (2026-12-20)
- Local changes: SwiftPM packaging (`Package.swift`), source layout, and a
  generated `openbios_data.inc` from `openbios-he/openbios-he.bin.zlib`.

## Licensing

- OpenPSF: GNU General Public License version 3 or later
  (`LICENSES/GPL-3.0-or-later.txt`)
- psflib: MIT (`LICENSES/MIT-psflib.txt`)
- Embedded OpenBIOS binary: MIT (`LICENSES/MIT-OpenBIOS.txt`)
- highly_experimental core: GPL-3.0-or-later via OpenPSF
  (`LICENSES/GPL-3.0-or-later.txt`)
