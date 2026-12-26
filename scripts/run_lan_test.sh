#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

RUNTIME_LINUX="${REPO_ROOT}/runtime/linux"
RUNTIME_WIN32="${REPO_ROOT}/runtime/win32"
WINE_PREFIX="${REPO_ROOT}/external/engine/wineprefix"
ARTIFACTS_DIR="${REPO_ROOT}/artifacts"

mkdir -p "${ARTIFACTS_DIR}"

XVFB_LINUX_PID=""
XVFB_WINE_PID=""
LINUX_PID=""
WINE_PID=""

kill_proc() {
    local pid="$1"
    if [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
        kill -9 "${pid}" 2>/dev/null || true
        wait "${pid}" 2>/dev/null || true
    fi
}

cleanup() {
    set +e
    WINEPREFIX="${WINE_PREFIX}" wineserver -k >/dev/null 2>&1 || true
    kill_proc "${LINUX_PID}"
    kill_proc "${WINE_PID}"
    kill_proc "${XVFB_LINUX_PID}"
    kill_proc "${XVFB_WINE_PID}"
}
trap cleanup EXIT INT TERM

for tool in Xvfb xdotool import compare wine; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        echo "ERROR: Required tool '${tool}' not found in PATH" >&2
        exit 1
    fi
done

for req in \
    "${RUNTIME_LINUX}/xash3d" \
    "${RUNTIME_LINUX}/vgui.so" \
    "${RUNTIME_LINUX}/cstrike/dlls/cs_i386.so" \
    "${RUNTIME_LINUX}/cstrike/dlls/cs.so" \
    "${RUNTIME_LINUX}/cstrike/cl_dlls/client_i386.so" \
    "${RUNTIME_LINUX}/cstrike/cl_dlls/client.so" \
    "${RUNTIME_LINUX}/cstrike/maps/de_dust2.bsp" \
    "${RUNTIME_WIN32}/xash3d.exe" \
    "${RUNTIME_WIN32}/cstrike/dlls/mp.dll" \
    "${RUNTIME_WIN32}/cstrike/cl_dlls/client.dll" \
    "${RUNTIME_WIN32}/cstrike/maps/de_dust2.bsp"; do
    if [[ ! -e "${req}" ]]; then
        echo "ERROR: Missing staged runtime file: ${req}" >&2
        exit 1
    fi
done

wait_for_pattern() {
    local file="$1"
    local pattern="$2"
    local timeout_sec="$3"
    local elapsed=0
    while (( elapsed < timeout_sec * 2 )); do
        if [[ -f "${file}" ]] && grep -qE "${pattern}" "${file}" 2>/dev/null; then
            return 0
        fi
        sleep 0.5
        elapsed=$((elapsed + 1))
    done
    return 1
}

wait_for_window() {
    local display="$1"
    local title="$2"
    local timeout_sec="$3"
    local elapsed=0
    while (( elapsed < timeout_sec * 2 )); do
        local wid
        wid="$(DISPLAY="${display}" xdotool search --onlyvisible --name "${title}" 2>/dev/null | head -n 1 || true)"
        if [[ -n "${wid}" ]]; then
            echo "${wid}"
            return 0
        fi
        sleep 0.5
        elapsed=$((elapsed + 1))
    done
    return 1
}

check_view_stable() {
    local img1="$1"
    local img2="$2"
    local label="$3"
    # Compare upper-center 400x220 3D scene region (avoids HUD timer at bottom and text at top-right)
    local rmse
    rmse="$(compare -metric RMSE \
        \( "${img1}" -crop 400x220+312+170 +repage \) \
        \( "${img2}" -crop 400x220+312+170 +repage \) \
        null: 2>&1 || true)"
    echo "  [stability] ${label} RMSE=${rmse}"
    local norm
    norm="$(echo "${rmse}" | sed -n 's/.*(\([0-9.]*\)).*/\1/p')"
    if [[ -z "${norm}" ]]; then
        echo "ERROR: Failed to parse RMSE output for ${label}: ${rmse}" >&2
        return 1
    fi
    awk -v val="${norm}" 'BEGIN { exit !(val < 0.05) }' || {
        echo "ERROR: ${label} view changed unexpectedly (possible mouse spin, RMSE=${rmse})" >&2
        return 1
    }
}

echo "=== [1/3] Starting Linux Host (Xvfb :98) + Wine Client (Xvfb :99) LAN Match ==="

Xvfb :98 -screen 0 1024x768x24 >/dev/null 2>&1 &
XVFB_LINUX_PID=$!
Xvfb :99 -screen 0 1024x768x24 >/dev/null 2>&1 &
XVFB_WINE_PID=$!
sleep 1

rm -f "${RUNTIME_LINUX}/engine.log" "${RUNTIME_WIN32}/engine.log"
rm -rf "${RUNTIME_LINUX}/cstrike/logs" "${RUNTIME_WIN32}/cstrike/logs"

(
    cd "${RUNTIME_LINUX}"
    export DISPLAY=:98
    export LD_LIBRARY_PATH=".:${LD_LIBRARY_PATH:-}"
    exec ./xash3d -game cstrike -windowed -width 800 -height 600 -console -log \
        -ip 127.0.0.1 -port 27015 -clientport 27005 \
        +sv_lan 1 +deathmatch 1 +maxplayers 8 \
        +mp_consistency 0 +log on +mp_logecho 1 \
        +name "LinuxPlayer" +map de_dust2
) > "${ARTIFACTS_DIR}/linux_host_stdout.log" 2>&1 &
LINUX_PID=$!

if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" '"LinuxPlayer<.*>" entered the game' 30; then
    echo "ERROR: LinuxPlayer failed to enter the game" >&2
    tail -n 40 "${RUNTIME_LINUX}/engine.log" >&2 || true
    exit 1
fi

WID_LINUX="$(wait_for_window ":98" "Counter-Strike" 15)"
echo "  [linux] Window ID: ${WID_LINUX}"
cat "/proc/${LINUX_PID}/maps" > "${ARTIFACTS_DIR}/linux_maps.txt" 2>/dev/null || true

# Dismiss MOTD and join Terrorist (1 -> 1)
sleep 1
DISPLAY=:98 xdotool windowfocus "${WID_LINUX}" 2>/dev/null || true
sleep 0.3
DISPLAY=:98 xdotool key Return
sleep 0.8
DISPLAY=:98 xdotool key 1
sleep 0.8
DISPLAY=:98 xdotool key 1

if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" '"LinuxPlayer<.*>" joined team "TERRORIST"' 15; then
    echo "ERROR: LinuxPlayer failed to join team TERRORIST" >&2
    tail -n 40 "${RUNTIME_LINUX}/engine.log" >&2 || true
    exit 1
fi
echo "  [linux] LinuxPlayer joined TERRORIST and spawned"

# Launch Wine client on :99 connecting to Linux host 127.0.0.1:27015
(
    cd "${RUNTIME_WIN32}"
    export DISPLAY=:99
    export WINEPREFIX="${WINE_PREFIX}"
    export WINEDLLOVERRIDES="mscoree,mshtml="
    export WINEDEBUG=-all
    exec wine xash3d.exe -game cstrike -vguiloader cl_dlls/client.dll \
        -windowed -width 800 -height 600 -console -log \
        -ip 127.0.0.1 -port 27025 -clientport 27006 \
        +name "WinePlayer" +connect 127.0.0.1:27015
) > "${ARTIFACTS_DIR}/wine_client_stdout.log" 2>&1 &
WINE_PID=$!

if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" '"WinePlayer<.*>" entered the game' 40; then
    echo "ERROR: WinePlayer failed to enter the game on Linux host" >&2
    tail -n 40 "${RUNTIME_LINUX}/engine.log" >&2 || true
    tail -n 40 "${RUNTIME_WIN32}/engine.log" >&2 || true
    exit 1
fi

WID_WINE="$(wait_for_window ":99" "Counter-Strike" 15)"
echo "  [wine]  Window ID: ${WID_WINE}"

# Dismiss MOTD and join Counter-Terrorist (2 -> 1)
sleep 1.5
DISPLAY=:99 xdotool windowfocus "${WID_WINE}" 2>/dev/null || true
sleep 0.3
DISPLAY=:99 xdotool key Return
sleep 0.8
DISPLAY=:99 xdotool key 2
sleep 0.8
DISPLAY=:99 xdotool key 1

if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" '"WinePlayer<.*>" joined team "CT"' 15; then
    echo "ERROR: WinePlayer failed to join team CT" >&2
    tail -n 40 "${RUNTIME_LINUX}/engine.log" >&2 || true
    exit 1
fi
echo "  [wine]  WinePlayer joined CT"

# Wait for Game_Commencing round restart + Round_Start so both players are spawned alive
if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" 'World triggered "Game_Commencing"' 15; then
    echo "ERROR: Game_Commencing did not trigger when both teams had players" >&2
    exit 1
fi
sleep 8
if ! wait_for_pattern "${RUNTIME_LINUX}/engine.log" 'World triggered "Round_Start"' 15; then
    echo "ERROR: Round_Start did not trigger after Game_Commencing" >&2
    exit 1
fi
sleep 1

# Capture active in-game LAN match screenshots
DISPLAY=:98 import -window root "${ARTIFACTS_DIR}/linux_client.png"
DISPLAY=:99 import -window root "${ARTIFACTS_DIR}/wine_client.png"

# Verify mouse look does not spin continuously (check 1.5s apart, then after mousemove)
sleep 1.5
DISPLAY=:98 import -window root "${ARTIFACTS_DIR}/linux_client_stable.png"
DISPLAY=:99 import -window root "${ARTIFACTS_DIR}/wine_client_stable.png"
check_view_stable "${ARTIFACTS_DIR}/linux_client.png" "${ARTIFACTS_DIR}/linux_client_stable.png" "linux_client (idle)"
check_view_stable "${ARTIFACTS_DIR}/wine_client.png" "${ARTIFACTS_DIR}/wine_client_stable.png" "wine_client (idle)"

DISPLAY=:98 xdotool mousemove_relative -- 50 0
DISPLAY=:99 xdotool mousemove_relative -- 50 0
sleep 0.8
DISPLAY=:98 import -window root "${ARTIFACTS_DIR}/linux_client_postmove1.png"
DISPLAY=:99 import -window root "${ARTIFACTS_DIR}/wine_client_postmove1.png"
sleep 1.2
DISPLAY=:98 import -window root "${ARTIFACTS_DIR}/linux_client_postmove2.png"
DISPLAY=:99 import -window root "${ARTIFACTS_DIR}/wine_client_postmove2.png"
check_view_stable "${ARTIFACTS_DIR}/linux_client_postmove1.png" "${ARTIFACTS_DIR}/linux_client_postmove2.png" "linux_client (post-mousemove)"
check_view_stable "${ARTIFACTS_DIR}/wine_client_postmove1.png" "${ARTIFACTS_DIR}/wine_client_postmove2.png" "wine_client (post-mousemove)"

rm -f \
    "${ARTIFACTS_DIR}/linux_client_stable.png" \
    "${ARTIFACTS_DIR}/wine_client_stable.png" \
    "${ARTIFACTS_DIR}/linux_client_postmove1.png" \
    "${ARTIFACTS_DIR}/linux_client_postmove2.png" \
    "${ARTIFACTS_DIR}/wine_client_postmove1.png" \
    "${ARTIFACTS_DIR}/wine_client_postmove2.png"

cp -f "${RUNTIME_LINUX}/engine.log" "${ARTIFACTS_DIR}/linux_host_engine.log"
cp -f "${RUNTIME_WIN32}/engine.log" "${ARTIFACTS_DIR}/wine_client_engine.log"
cat "${RUNTIME_LINUX}/cstrike/logs/"*.log > "${ARTIFACTS_DIR}/linux_server.log" 2>/dev/null || true

WINEPREFIX="${WINE_PREFIX}" wineserver -k >/dev/null 2>&1 || true
kill_proc "${LINUX_PID}"; LINUX_PID=""
kill_proc "${WINE_PID}"; WINE_PID=""
kill_proc "${XVFB_LINUX_PID}"; XVFB_LINUX_PID=""
kill_proc "${XVFB_WINE_PID}"; XVFB_WINE_PID=""

echo "=== [2/3] Explicit Wine mp.dll Server Verification (Xvfb :99, port 27016) ==="

Xvfb :99 -screen 0 1024x768x24 >/dev/null 2>&1 &
XVFB_WINE_PID=$!
sleep 1

rm -f "${RUNTIME_WIN32}/engine.log"
rm -rf "${RUNTIME_WIN32}/cstrike/logs"

(
    cd "${RUNTIME_WIN32}"
    export DISPLAY=:99
    export WINEPREFIX="${WINE_PREFIX}"
    export WINEDLLOVERRIDES="mscoree,mshtml="
    export WINEDEBUG=-all
    exec wine xash3d.exe -game cstrike -vguiloader cl_dlls/client.dll \
        -windowed -width 800 -height 600 -console -log \
        -ip 127.0.0.1 -port 27016 -clientport 27006 \
        +sv_lan 1 +deathmatch 1 +maxplayers 8 \
        +mp_consistency 0 +log on +mp_logecho 1 \
        +name "WineHost" +map de_dust2
) > "${ARTIFACTS_DIR}/wine_mp_stdout.log" 2>&1 &
WINE_PID=$!

if ! wait_for_pattern "${RUNTIME_WIN32}/engine.log" '"WineHost<.*>" entered the game' 35; then
    echo "ERROR: WineHost failed to enter the game on mp.dll server" >&2
    tail -n 40 "${RUNTIME_WIN32}/engine.log" >&2 || true
    exit 1
fi

WID_WINE_HOST="$(wait_for_window ":99" "Counter-Strike" 15)"
sleep 1
DISPLAY=:99 xdotool windowfocus "${WID_WINE_HOST}" 2>/dev/null || true
sleep 0.3
DISPLAY=:99 xdotool key Return
sleep 0.8
DISPLAY=:99 xdotool key 2
sleep 0.8
DISPLAY=:99 xdotool key 1

if ! wait_for_pattern "${RUNTIME_WIN32}/engine.log" '"WineHost<.*>" joined team "CT"' 15; then
    echo "ERROR: WineHost failed to join team CT on mp.dll server" >&2
    tail -n 40 "${RUNTIME_WIN32}/engine.log" >&2 || true
    exit 1
fi
sleep 2
DISPLAY=:99 import -window root "${ARTIFACTS_DIR}/wine_mp_server.png"

cp -f "${RUNTIME_WIN32}/engine.log" "${ARTIFACTS_DIR}/wine_mp_engine.log"
cat "${RUNTIME_WIN32}/cstrike/logs/"*.log > "${ARTIFACTS_DIR}/wine_mp_server.log" 2>/dev/null || true

WINEPREFIX="${WINE_PREFIX}" wineserver -k >/dev/null 2>&1 || true
kill_proc "${WINE_PID}"; WINE_PID=""
kill_proc "${XVFB_WINE_PID}"; XVFB_WINE_PID=""

echo "=== [3/3] Asserting Log & Artifact Invariants ==="

assert_grep() {
    local file="$1"
    local pattern="$2"
    local desc="$3"
    if ! grep -qE "${pattern}" "${file}"; then
        echo "ASSERTION FAILED (${desc}): pattern '${pattern}' not found in ${file}" >&2
        exit 1
    fi
    echo "  [ok] ${desc}"
}

assert_not_grep() {
    local file="$1"
    local pattern="$2"
    local desc="$3"
    if grep -qiE "${pattern}" "${file}"; then
        echo "ASSERTION FAILED (${desc}): forbidden pattern '${pattern}' found in ${file}" >&2
        grep -niE "${pattern}" "${file}" | head -n 5 >&2
        exit 1
    fi
    echo "  [ok] ${desc}"
}

assert_grep "${ARTIFACTS_DIR}/linux_maps.txt" "cstrike/dlls/cs_i386\.so" "Linux mapped cs_i386.so"
assert_grep "${ARTIFACTS_DIR}/linux_maps.txt" "cstrike/cl_dlls/client_i386\.so" "Linux mapped client_i386.so"
assert_grep "${ARTIFACTS_DIR}/linux_maps.txt" "runtime/linux/vgui\.so" "Linux mapped vgui.so"

assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" '8 player server started' "Linux server started 8-player game"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" 'Started map "de_dust2"' "Linux hosted de_dust2"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" '"LinuxPlayer<.*>" entered the game' "LinuxPlayer entered the game"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" '"LinuxPlayer<.*>" joined team "TERRORIST"' "LinuxPlayer joined TERRORIST"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" '"WinePlayer<.*>" entered the game' "WinePlayer entered the game on Linux host"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" '"WinePlayer<.*>" joined team "CT"' "WinePlayer joined CT on Linux host"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" 'World triggered "Game_Commencing"' "Game_Commencing triggered in LAN match"
assert_grep "${ARTIFACTS_DIR}/linux_host_engine.log" 'World triggered "Round_Start"' "Round_Start triggered in LAN match"

assert_grep "${ARTIFACTS_DIR}/wine_client_engine.log" "Note: cl_dlls/client\.dll uses Windows API for mouse input" "Wine client loaded cl_dlls/client.dll"
assert_grep "${ARTIFACTS_DIR}/wine_client_engine.log" "Server #1" "Wine client connected to Server #1"
assert_grep "${ARTIFACTS_DIR}/wine_client_engine.log" "Setting up renderer\.\.\." "Wine client initialized renderer for de_dust2"

assert_grep "${ARTIFACTS_DIR}/wine_mp_engine.log" '8 player server started' "Wine mp.dll started 8-player server"
assert_grep "${ARTIFACTS_DIR}/wine_mp_engine.log" 'Started map "de_dust2"' "Wine mp.dll hosted de_dust2"
assert_grep "${ARTIFACTS_DIR}/wine_mp_engine.log" '"WineHost<.*>" entered the game' "WineHost entered the game on mp.dll"
assert_grep "${ARTIFACTS_DIR}/wine_mp_engine.log" '"WineHost<.*>" joined team "CT"' "WineHost joined CT on mp.dll"

for logf in \
    "${ARTIFACTS_DIR}/linux_host_engine.log" \
    "${ARTIFACTS_DIR}/wine_client_engine.log" \
    "${ARTIFACTS_DIR}/wine_mp_engine.log"; do
    assert_not_grep "${logf}" "clc_bad|Segmentation fault|Crash: address|Sys_Error|Host_Error|model_check|bad model|exceeded.*bounds" "No fatal/model_check errors in $(basename "${logf}")"
done

for png in \
    "${ARTIFACTS_DIR}/linux_client.png" \
    "${ARTIFACTS_DIR}/wine_client.png" \
    "${ARTIFACTS_DIR}/wine_mp_server.png"; do
    if [[ ! -s "${png}" ]]; then
        echo "ERROR: Missing or empty screenshot ${png}" >&2
        exit 1
    fi
    echo "  [ok] Screenshot captured: ${png} ($(stat -c%s "${png}") bytes)"
done

echo "=== ALL LAN & WINE MP.DLL VERIFICATION CHECKS PASSED ==="
