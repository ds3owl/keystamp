# Third-party notices

## AutoHotkey

The installer and the release zip of Keystamp contain `Keystamp.exe`. This file is the unmodified `AutoHotkey64.exe` from AutoHotkey v2.0.35, renamed. It runs the script `Keystamp.ahk`, which sits next to it.

- Project: https://www.autohotkey.com/
- License: GNU General Public License, version 2. The full text is in `AutoHotkey-license.txt`, next to `Keystamp.exe`.
- Source code for this exact version: https://github.com/AutoHotkey/AutoHotkey/tree/v2.0.35
  The same source archive is also attached to each Keystamp release.
- SHA-256 of `AutoHotkey64.exe` v2.0.35: `e4177faaf1e41bf75e1bb6ad16ad89707e8c540d980ea5b2e1c4f0121958bc06`

AutoHotkey is not part of this repository. `build.ps1` downloads the official zip and checks its SHA-256 before it packs the release.

The MIT license in `LICENSE` covers Keystamp's own files only. It does not change the license of AutoHotkey.
