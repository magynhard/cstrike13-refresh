# Third-Party Notices

This repository vendors third-party source trees alongside original build,
compatibility, and automation files (which are licensed under the MIT License
in [`LICENSE`](LICENSE)).

Proprietary Half-Life / Counter-Strike game assets (`.bsp`, `.wad`, `.pak`,
`.mdl`, `.wav`, `.spr`, etc.) and prebuilt Xash3D-FWGS engine binaries are
**not** included in this repository.

## 1. `sdk-decomps/`
- **Upstream:** <https://github.com/FWGS/sdk-decomps>
- **Branch / Commit:** `counter-strike` @ `ffb6e62e22ae63fe43520942dcd12a6aabdfa194` (Counter-Strike 1.3)
- **License / Terms:** **Not OSI open-source (incompatible with GPL).** Derived from Valve's Half-Life 1 SDK and retains the original Valve LLC non-commercial license headers (*"restricted to non-commercial enhancements to products from Valve LLC"*) and Id Software (1996) copyright notices in individual source files.

## 2. `external/freevgui/`
- **Upstream:** <https://github.com/FWGS/freevgui>
- **Commit:** `410c35cd7ed4271ebc0b49ddb5351a248447c319` (with a local MinGW export fix in `external/freevgui/vgui.h`)
- **Copyright:** Nagist, Valve Software, Alibek Omarov
- **License:** **BSD-3-Clause** — see [`external/freevgui/LICENSE`](external/freevgui/LICENSE).

## 3. `external/xash3d-fwgs-headers/`
- **Upstream:** <https://github.com/FWGS/xash3d-fwgs>
- **Files:** `vgui_api.h`, `cursor_type.h`, `key_modifiers.h`
- **Copyright:** Mittorn / FWGS Team
- **License:** **Unlicense / Public Domain** (see individual file headers).
