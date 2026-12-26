# AGENTS.md

## Mission & Priorities
- **Primary target:** Native **32-bit Linux (`i386`, `-m32`)** Counter-Strike 1.3 (`cs_i386.so`, `client_i386.so`, `vgui.so`) running on **Xash3D-FWGS**.
- **Mandatory secondary target:** **32-bit Windows** (`mp.dll`, `client.dll`): cross-built and tested via MinGW (`i686-w64-mingw32`) on Linux, with MSVC (`-A Win32`) as the primary native Windows target (pending Windows-host verification tracked in `TODO.md`). Never break Windows builds or Linux ↔ Windows LAN compatibility.
- **Licensing:** Original project-authored files are MIT-licensed (`LICENSE`); vendored components (`sdk-decomps/`, `external/freevgui/`, `external/xash3d-fwgs-headers/`) retain their upstream licenses documented in `THIRD_PARTY_NOTICES.md` (`sdk-decomps/` is Valve HL1 SDK non-commercial, not GPL-compatible).

## Repository Structure (Single Monorepo)
- This is a **vendored monorepo** — do **not** create nested `.git` directories inside `sdk-decomps/` or `external/freevgui/`.
- Commit `385c85c` is the unmodified upstream baseline (`FWGS/sdk-decomps @ ffb6e62`, `FWGS/freevgui @ 410c35c`, `external/xash3d-fwgs-headers/`). Use `git diff 385c85c..HEAD` to inspect all porting changes.
- **Never commit or stage:** `external/downloads/`, `external/engine/`, `runtime/`, `build/`, `build-win32/`, `artifacts/`, or proprietary HL1 / CS 1.3 game assets.

## Build, Staging & Verification Workflow
- **Linux 32-bit build:**
  ```bash
  cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo   # if not yet configured
  cmake --build build
  ```
  Outputs: `build/cstrike/dlls/cs_i386.so`, `build/cstrike/cl_dlls/client_i386.so`, `build/vgui.so`.
- **Windows 32-bit MinGW cross-build:**
  ```bash
  cmake -S . -B build-win32 -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_TOOLCHAIN_FILE=cmake/toolchain-mingw32.cmake
  cmake --build build-win32
  ```
  Outputs: `build-win32/cstrike/dlls/mp.dll`, `build-win32/cstrike/cl_dlls/client.dll`.
- **Staging caveat:** `cmake --build` does **not** copy binaries into `runtime/`. Before testing in Xash3D-FWGS, copy updated outputs explicitly (or re-run `./scripts/setup_assets_and_engine.sh`):
  ```bash
  cp -f build/cstrike/dlls/cs_i386.so runtime/linux/cstrike/dlls/cs_i386.so
  cp -f build/cstrike/cl_dlls/client_i386.so runtime/linux/cstrike/cl_dlls/client_i386.so
  cp -f build-win32/cstrike/dlls/mp.dll runtime/win32/cstrike/dlls/mp.dll
  cp -f build-win32/cstrike/cl_dlls/client.dll runtime/win32/cstrike/cl_dlls/client.dll
  ```
- **Verification checklist before concluding changes:**
  1. `cmake --build build` exits `0`; check ELF exports with `nm -D --defined-only` when touching exported functions.
  2. `cmake --build build-win32` exits `0`; check PE exports with `i686-w64-mingw32-objdump -p` when touching exported functions.
  3. Copy rebuilt libraries into `runtime/linux/` and `runtime/win32/`.
  4. Run `./scripts/run_lan_test.sh` (exits `0`, logs + screenshots in `artifacts/`) whenever runtime, gameplay, input, VGUI, or networking code changes.

## Critical Porting Invariants (Do Not Regress)

1. **Latin-1 & CRLF in `sdk-decomps/`:**
   - Some source files contain Latin-1 bytes (e.g. `0xA9` copyright sign) and CRLF line endings. Preserve original encoding and line endings. If UTF-8-strict edit tools treat a file as binary, patch it via Python using `encoding="latin1"` / binary byte replacements.

2. **`compat/linux_compat.h` C & C++ dual-mode:**
   - Force-included via `-include` for both C (`pm_shared/*.c`, `-std=gnu99`) and C++ (`*.cpp`, `-std=gnu++98 -fpermissive -fno-exceptions -fno-rtti`).
   - Guard any C++-only syntax with `#ifdef __cplusplus`.
   - Do not collide with `BYTE`/`ULONG` (`sdk-decomps/dlls/extdll.h`), `ulong` (`sdk-decomps/utils/vgui/include/VGUI.h`), or `wrect_t` (`sdk-decomps/cl_dll/wrect.h`).

3. **Exports, linker flags & Linux symlinks:**
   - `CMakeLists.txt` enforces a 32-bit Windows toolchain (`CMAKE_SIZEOF_VOID_P` must be 4).
   - Both Linux and MinGW enforce `-Wl,--no-undefined`.
   - MinGW uses `-Wl,--kill-at` and intentionally omits `dlls/mp.def` so `__declspec(dllexport)` auto-exports remain intact alongside unmangled `GiveFnptrsToDll`; MSVC includes `sdk-decomps/dlls/mp.def`.
   - `runtime/linux/cstrike/` requires symlinks `dlls/cs.so -> cs_i386.so` and `cl_dlls/client.so -> client_i386.so` because Xash3D-FWGS strips `_i386` / probes `client.so`.

4. **VGUI 1 (`freevgui`) split & vtable parity:**
   - Linux builds shared `vgui.so` and links `client_i386.so` against it (`$ORIGIN` RPATH).
   - Windows builds static `freevgui` (`-DINTERNAL_VGUI_SUPPORT`) into `client.dll` with forced API symbols (`-Wl,-u,_GetVGUISupportAPI -Wl,-u,_InitVGUISupportAPI` on MinGW, `/INCLUDE:_GetVGUISupportAPI /INCLUDE:_InitVGUISupportAPI` on MSVC). Running Windows/Wine requires `-vguiloader cl_dlls/client.dll`.
   - Keep the `#if defined(_WIN32)` export fix in `external/freevgui/vgui.h`, the `!defined(INTERNAL_VGUI_SUPPORT)` guard on `VGUIAPI` in `sdk-decomps/utils/vgui/include/VGUI.h`, and vtable/signature parity in `sdk-decomps/utils/vgui/include/`.

5. **Xash3D-FWGS native relative mouse input (`sdk-decomps/cl_dll/inputw32.cpp`):**
   - Both `client_i386.so` and `client.dll` **must** export `IN_ClientLookEvent` **and** `IN_ClientMoveEvent` with `extern "C"` linkage. Xash3D-FWGS calls `pfnMoveEvent` unconditionally whenever `pfnLookEvent != NULL`; omitting `IN_ClientMoveEvent` crashes the client.
   - Xash3D-FWGS `IN_CollectInput` already scales deltas by `m_yaw`/`m_pitch` (`yaw = -dx * m_yaw`, `pitch = +dy * m_pitch`) — do not apply `m_yaw`/`m_pitch` a second time.
   - Never revert Linux camera look to `gEngfuncs.GetMousePosition`; it clamps to window edges and causes a turn lock. Keep `CS13_GetCursorPos`/`CS13_SetCursorPos` only for `in_camera.cpp` and legacy `_WIN32` fallback.
