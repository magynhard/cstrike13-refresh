#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

DOWNLOAD_DIR="${REPO_ROOT}/external/downloads"
ENGINE_DIR="${REPO_ROOT}/external/engine"
RUNTIME_LINUX="${REPO_ROOT}/runtime/linux"
RUNTIME_WIN32="${REPO_ROOT}/runtime/win32"

HL1110_URL="https://files.repeatoffender.net/download.php?file=18"
HL1110_REFERER="https://files.repeatoffender.net/details.php?file=18"
HL1110_MD5="7c5f2079ad6d62ea639b026e9fa972e2"
HLDS3110_URL="http://eisbaer.essentrix.net/halflife/hl_linux/hlds_l3110.tar.gz"
CS13_URL="http://eisbaer.essentrix.net/halflife/cs_win32/csv13full.exe"
XASH_LINUX_URL="https://github.com/FWGS/xash3d-fwgs/releases/download/continuous/xash3d-fwgs-linux-i386.tar.gz"
XASH_WIN32_URL="https://github.com/FWGS/xash3d-fwgs/releases/download/continuous/xash3d-fwgs-win32-i386.7z"

mkdir -p "${DOWNLOAD_DIR}" "${ENGINE_DIR}" "${RUNTIME_LINUX}" "${RUNTIME_WIN32}"

echo "=== [1/4] Downloading archives into ${DOWNLOAD_DIR} ==="

download_simple() {
    local url="$1"
    local dest="$2"
    if [[ -s "${dest}" ]]; then
        echo "  [cached] ${dest}"
        return 0
    fi
    echo "  [fetch]  ${url} -> ${dest}"
    curl -fL --retry 3 -o "${dest}.part" "${url}"
    mv "${dest}.part" "${dest}"
}

# HL 1.1.1.0 patch (requires session cookie + Referer for Olate Download)
HL1110_EXE="${DOWNLOAD_DIR}/hl1110.exe"
if [[ -s "${HL1110_EXE}" ]] && [[ "$(md5sum "${HL1110_EXE}" | awk '{print $1}')" == "${HL1110_MD5}" ]]; then
    echo "  [cached] ${HL1110_EXE} (MD5 verified)"
else
    echo "  [fetch]  ${HL1110_URL} -> ${HL1110_EXE}"
    COOKIE_JAR="$(mktemp)"
    trap 'rm -f "${COOKIE_JAR}"' EXIT
    curl -sSf -c "${COOKIE_JAR}" -o /dev/null "${HL1110_REFERER}"
    curl -fL --retry 3 -b "${COOKIE_JAR}" -e "${HL1110_REFERER}" -o "${HL1110_EXE}.part" "${HL1110_URL}"
    rm -f "${COOKIE_JAR}"
    trap - EXIT
    GOT_MD5="$(md5sum "${HL1110_EXE}.part" | awk '{print $1}')"
    if [[ "${GOT_MD5}" != "${HL1110_MD5}" ]]; then
        echo "ERROR: hl1110.exe MD5 mismatch: got ${GOT_MD5}, expected ${HL1110_MD5}" >&2
        rm -f "${HL1110_EXE}.part"
        exit 1
    fi
    mv "${HL1110_EXE}.part" "${HL1110_EXE}"
    echo "  [ok]     hl1110.exe MD5 ${GOT_MD5} verified"
fi

# Base Half-Life 1.1.1.0 valve/ assets (pak0.pak, halflife.wad, liquids.wad, decals.wad, etc.)
HLDS3110_TGZ="${DOWNLOAD_DIR}/hlds_l3110.tar.gz"
download_simple "${HLDS3110_URL}" "${HLDS3110_TGZ}"

# Counter-Strike 1.3 full installer
CS13_EXE="${DOWNLOAD_DIR}/csv13full.exe"
download_simple "${CS13_URL}" "${CS13_EXE}"

# Xash3D-FWGS official Linux i386 and Win32 i386 releases
XASH_LINUX_TGZ="${DOWNLOAD_DIR}/xash3d-fwgs-linux-i386.tar.gz"
XASH_WIN32_7Z="${DOWNLOAD_DIR}/xash3d-fwgs-win32-i386.7z"
download_simple "${XASH_LINUX_URL}" "${XASH_LINUX_TGZ}"
download_simple "${XASH_WIN32_URL}" "${XASH_WIN32_7Z}"

echo "=== [2/4] Extracting Xash3D-FWGS and HL/CS assets into ${ENGINE_DIR} ==="

XASH_LINUX_DIR="${ENGINE_DIR}/xash3d-linux"
if [[ ! -x "${XASH_LINUX_DIR}/xash3d-fwgs-linux-i386/xash3d" ]]; then
    mkdir -p "${XASH_LINUX_DIR}"
    tar -xzf "${XASH_LINUX_TGZ}" -C "${XASH_LINUX_DIR}"
    echo "  [extracted] ${XASH_LINUX_DIR}"
else
    echo "  [cached]    ${XASH_LINUX_DIR}"
fi

XASH_WIN32_DIR="${ENGINE_DIR}/xash3d-win32"
if [[ ! -f "${XASH_WIN32_DIR}/xash3d.exe" ]]; then
    mkdir -p "${XASH_WIN32_DIR}"
    7z x -y -o"${XASH_WIN32_DIR}" "${XASH_WIN32_7Z}" > /dev/null
    echo "  [extracted] ${XASH_WIN32_DIR}"
else
    echo "  [cached]    ${XASH_WIN32_DIR}"
fi

HLDS_EXTRACT_DIR="${ENGINE_DIR}/hlds_l3110"
if [[ ! -f "${HLDS_EXTRACT_DIR}/hlds_l/valve/pak0.pak" ]] || [[ ! -f "${HLDS_EXTRACT_DIR}/hlds_l/valve/halflife.wad" ]]; then
    mkdir -p "${HLDS_EXTRACT_DIR}"
    tar -xzf "${HLDS_EXTRACT_DIR}/../../downloads/hlds_l3110.tar.gz" -C "${HLDS_EXTRACT_DIR}" hlds_l/valve
    echo "  [extracted] ${HLDS_EXTRACT_DIR}/hlds_l/valve"
else
    echo "  [cached]    ${HLDS_EXTRACT_DIR}/hlds_l/valve"
fi

WINEPREFIX_EXTRACT="${ENGINE_DIR}/wineprefix"
HL_PATCH_VALVE="${WINEPREFIX_EXTRACT}/drive_c/SIERRA/Half-Life/valve"
# Check both possible Wise target paths for csv13full.exe
find_cs_dir() {
    if [[ -f "${WINEPREFIX_EXTRACT}/drive_c/SIERRA/Half-Life/cstrike/maps/de_dust2.bsp" ]]; then
        echo "${WINEPREFIX_EXTRACT}/drive_c/SIERRA/Half-Life/cstrike"
    elif [[ -f "${WINEPREFIX_EXTRACT}/drive_c/cstrike/maps/de_dust2.bsp" ]]; then
        echo "${WINEPREFIX_EXTRACT}/drive_c/cstrike"
    fi
}

CS_SRC_DIR="$(find_cs_dir || true)"
if [[ ! -f "${HL_PATCH_VALVE}/titles.txt" ]] || [[ -z "${CS_SRC_DIR}" ]]; then
    if [[ ! -f "${WINEPREFIX_EXTRACT}/drive_c/windows/system32/kernel32.dll" ]]; then
        mkdir -p "${WINEPREFIX_EXTRACT}"
        WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
            xvfb-run -a wineboot --init
    fi

    mkdir -p "${WINEPREFIX_EXTRACT}/drive_c/SIERRA/Half-Life/valve"
    touch "${WINEPREFIX_EXTRACT}/drive_c/SIERRA/Half-Life/hl.exe"

    WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
        wine reg add 'HKLM\Software\Valve\Half-Life' /v InstallPath /t REG_SZ /d 'C:\SIERRA\Half-Life' /f /reg:32 >/dev/null
    WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
        wine reg add 'HKCU\Software\Valve\Half-Life\Settings' /v InstallPath /t REG_SZ /d 'C:\SIERRA\Half-Life' /f /reg:32 >/dev/null
    WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
        wine reg add 'HKLM\Software\Sierra On-Line\Half-Life' /v Directory /t REG_SZ /d 'C:\SIERRA\Half-Life' /f /reg:32 >/dev/null

    if [[ ! -f "${HL_PATCH_VALVE}/titles.txt" ]]; then
        echo "  [extracting] hl1110.exe /S via Wine"
        (cd "${WINEPREFIX_EXTRACT}/drive_c" && \
            WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
                xvfb-run -a wine "${HL1110_EXE}" /S)
    fi

    CS_SRC_DIR="$(find_cs_dir || true)"
    if [[ -z "${CS_SRC_DIR}" ]]; then
        echo "  [extracting] csv13full.exe /S via Wine"
        (cd "${WINEPREFIX_EXTRACT}/drive_c" && \
            WINEPREFIX="${WINEPREFIX_EXTRACT}" WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all \
                xvfb-run -a wine "${CS13_EXE}" /S)
        CS_SRC_DIR="$(find_cs_dir || true)"
    fi

    WINEPREFIX="${WINEPREFIX_EXTRACT}" wineserver -k >/dev/null 2>&1 || true
fi

if [[ -z "${CS_SRC_DIR}" ]] || [[ ! -f "${CS_SRC_DIR}/maps/de_dust2.bsp" ]]; then
    echo "ERROR: Failed to extract Counter-Strike 1.3 assets from csv13full.exe" >&2
    exit 1
fi
echo "  [ok]        HL patch valve: ${HL_PATCH_VALVE}"
echo "  [ok]        CS 1.3 source:  ${CS_SRC_DIR}"

echo "=== [3/4] Staging ${RUNTIME_LINUX} and ${RUNTIME_WIN32} ==="

stage_runtime() {
    local target_dir="$1"
    local engine_src="$2"
    local extras_src="$3"

    # Copy engine binaries (preserving symlinks)
    cp -a "${engine_src}/." "${target_dir}/"

    # Stage base Half-Life 1.1.1.0 valve/ (hlds_l3110 base + hl1110 patch overlay + xash3d extras.pk3)
    mkdir -p "${target_dir}/valve"
    cp -a "${HLDS_EXTRACT_DIR}/hlds_l/valve/." "${target_dir}/valve/"
    cp -a "${HL_PATCH_VALVE}/." "${target_dir}/valve/"
    if [[ -f "${extras_src}/extras.pk3" ]]; then
        cp -f "${extras_src}/extras.pk3" "${target_dir}/valve/extras.pk3"
    fi

    # Stage Counter-Strike 1.3 cstrike/
    mkdir -p "${target_dir}/cstrike"
    cp -a "${CS_SRC_DIR}/." "${target_dir}/cstrike/"

    # Configure cstrike/liblist.gam cleanly
    cat > "${target_dir}/cstrike/liblist.gam" <<'EOF'
game "Counter-Strike"
url_info "www.counter-strike.net"
url_dl ""
version "1.3"
size "184000000"
svonly "0"
type "multiplayer_only"
cldll "1"
hlversion "1108"
nomodels "1"
nohimodel "1"
mpentity "info_player_start"
gamedll "dlls\mp.dll"
gamedll_linux "dlls/cs_i386.so"
trainmap "tr_1"
EOF
}

stage_runtime "${RUNTIME_LINUX}" "${XASH_LINUX_DIR}/xash3d-fwgs-linux-i386" "${XASH_LINUX_DIR}/xash3d-fwgs-linux-i386/valve"
stage_runtime "${RUNTIME_WIN32}" "${XASH_WIN32_DIR}" "${XASH_WIN32_DIR}/valve"

# On Linux runtime, remove Win32 game DLLs from cstrike/ so only Linux .so binaries are used
rm -f "${RUNTIME_LINUX}/cstrike/dlls/mp.dll" "${RUNTIME_LINUX}/cstrike/cl_dlls/client.dll"

echo "=== [4/4] Copying compiled Counter-Strike 1.3 binaries (if built) ==="

copy_if_exists() {
    local src="$1"
    local dst="$2"
    if [[ -f "${src}" ]]; then
        mkdir -p "$(dirname "${dst}")"
        cp -f "${src}" "${dst}"
        echo "  [copied]  ${src} -> ${dst}"
        return 0
    else
        echo "  [skipped] ${src} not built yet"
        return 1
    fi
}

if copy_if_exists "${REPO_ROOT}/build/cstrike/dlls/cs_i386.so" "${RUNTIME_LINUX}/cstrike/dlls/cs_i386.so"; then
    # Xash3D-FWGS strips the _i386 suffix from liblist.gam's gamedll_linux ("dlls/cs_i386.so")
    # and probes dlls/cs.so; provide a cs.so -> cs_i386.so symlink while keeping cs_i386.so intact.
    ln -sf "cs_i386.so" "${RUNTIME_LINUX}/cstrike/dlls/cs.so"
    echo "  [linked]  ${RUNTIME_LINUX}/cstrike/dlls/cs.so -> cs_i386.so"
fi
if copy_if_exists "${REPO_ROOT}/build/cstrike/cl_dlls/client_i386.so" "${RUNTIME_LINUX}/cstrike/cl_dlls/client_i386.so"; then
    # Xash3D-FWGS probes cl_dlls/client.so by default unless -clientlib is specified;
    # provide a client.so -> client_i386.so symlink while keeping client_i386.so intact.
    ln -sf "client_i386.so" "${RUNTIME_LINUX}/cstrike/cl_dlls/client.so"
    echo "  [linked]  ${RUNTIME_LINUX}/cstrike/cl_dlls/client.so -> client_i386.so"
fi

copy_if_exists "${REPO_ROOT}/build-win32/cstrike/dlls/mp.dll" "${RUNTIME_WIN32}/cstrike/dlls/mp.dll" || true
copy_if_exists "${REPO_ROOT}/build-win32/cstrike/cl_dlls/client.dll" "${RUNTIME_WIN32}/cstrike/cl_dlls/client.dll" || true

echo "=== Setup complete ==="
