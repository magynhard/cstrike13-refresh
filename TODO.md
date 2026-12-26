# TODO — Native Windows (MSVC) Verification & Follow-Up

Linux 32-bit (`-m32`) and Windows 32-bit MinGW cross-builds (`i686-w64-mingw32`)
are built and verified end-to-end (including Linux ↔ Wine LAN tests). The
known MSVC CMake/header blockers have been addressed in `CMakeLists.txt`,
`cmake/freevgui.cmake`, and `sdk-decomps/utils/vgui/include/VGUI.h`, but the
following items still need to be executed and verified on a real Windows host
with Visual Studio (MSVC x86 / Win32).

## 1. MSVC Win32 Build Verification
- [ ] Configure and build with Visual Studio (32-bit Win32 toolchain):
  ```bat
  cmake -S . -B build-msvc -A Win32
  cmake --build build-msvc --config RelWithDebInfo
  ```
- [ ] Verify `mp.dll` exports unmangled `GiveFnptrsToDll`, `GetEntityAPI`, `GetEntityAPI2`, and entity spawn functions:
  ```bat
  dumpbin /EXPORTS build-msvc\cstrike\dlls\RelWithDebInfo\mp.dll
  ```
- [ ] Check `sdk-decomps/dlls/h_export.cpp` + `sdk-decomps/dlls/mp.def` for `LNK4197` duplicate-export warnings on `GiveFnptrsToDll`. If emitted, omit `EXPORT` on `GiveFnptrsToDll` under `_MSC_VER` while preserving it for `__MINGW32__`.
- [ ] Verify `client.dll` exports `Initialize`, `HUD_*`, `IN_ClientLookEvent`, `IN_ClientMoveEvent`, `GetVGUISupportAPI`, and `InitVGUISupportAPI`:
  ```bat
  dumpbin /EXPORTS build-msvc\cstrike\cl_dlls\RelWithDebInfo\client.dll
  ```
- [ ] Fix any modern MSVC / UCRT / Windows SDK diagnostics in legacy 2001 VC6 code:
  - `_snprintf` / `snprintf` macro collisions (if any)
  - `winsock.h` vs `windows.h` header order in `sdk-decomps/cl_dll/hud_servers.cpp`
  - `/Zc:forScope-` if legacy `for`-loop variable scope leaks across statements
  - inline `_asm` blocks in `sdk-decomps/common/mathlib.h`
  - `external/freevgui/` C++11 vtable/ABI compatibility with MSVC
- [ ] Optionally set `RUNTIME_OUTPUT_DIRECTORY_<CONFIG>` (or keep multi-config subfolders documented) if binaries should land directly in `build-msvc/cstrike/{dlls,cl_dlls}/` instead of `.../RelWithDebInfo/`.

## 2. Native Windows Setup & Runtime Testing
- [ ] Add `scripts/setup_assets_and_engine.ps1` (PowerShell equivalent of `scripts/setup_assets_and_engine.sh`) to fetch/stage Xash3D-FWGS Win32 + HL 1.1.1.0 / CS 1.3 assets on Windows without WSL/Wine.
- [ ] Run MSVC-built `mp.dll` + `client.dll` under native Windows Xash3D-FWGS:
  ```bat
  xash3d.exe -game cstrike -vguiloader cl_dlls/client.dll -console
  ```
- [ ] Verify unbounded relative mouse look, buy menu, scoreboard, sound, and a real Windows ↔ Linux LAN match.

## 3. Optional Repository Cleanup
- [ ] Decide whether to keep or remove unused legacy upstream files in `sdk-decomps/`:
  - `sdk-decomps/utils/vgui/lib/win32_vc6/vgui.lib` (412 KB, unused because `freevgui` is built from source)
  - SourceSafe metadata files (`*.scc`)
