# CLibgme

Vendored libgme (Game Music Emu) 0.6.5 source used by the Materiii audio
engine.

- Upstream: <https://github.com/libgme/game-music-emu> (tag `0.6.5`)
- Published fork: <https://github.com/AlexWoodblock/game-music-emu>
- License: LGPL-2.1-or-later (`LICENSES/LGPL-2.1-or-later.txt`; upstream
  GPL-2.0 base text in `LICENSES/GPL-2.0.txt`)
- Local modification: `gme/blargg_config.h` enables `HAVE_ZLIB_H` for
  compressed VGM support.
- Sync script: `Scripts/upload-libgme.sh`

The fork copies the `gme/` tree and license notices and tags each sync with
the corresponding Materiii source commit.
