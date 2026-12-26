cmake_minimum_required(VERSION 3.16)
project(cstrike13 LANGUAGES C CXX)

# Oriented on FWGS/cs16-client and FWGS/hlsdk-portable, targeting the
# FWGS/sdk-decomps Counter-Strike 1.3 tree (commit ffb6e62).

option(CS13_BUILD_32BIT "Build 32-bit i386 binaries with -m32 on Linux" ON)
option(CS13_INCLUDE_WIN32_INPUT "Include original cl_dll/inputw32.cpp" ON)

set(SDK_DIR "${CMAKE_CURRENT_SOURCE_DIR}/sdk-decomps")
set(COMPAT_HEADER "${CMAKE_CURRENT_SOURCE_DIR}/compat/linux_compat.h")

if(NOT EXISTS "${SDK_DIR}/dlls/mp.dsp" OR NOT EXISTS "${SDK_DIR}/cl_dll/cl_dll.dsp")
	message(FATAL_ERROR "Expected Counter-Strike 1.3 source tree in ${SDK_DIR}")
endif()

if(UNIX AND NOT WIN32 AND CS13_BUILD_32BIT)
	add_compile_options(-m32)
	add_link_options(-m32)
	message(STATUS "Building 32-bit Linux (i386, -m32) targets")
elseif(WIN32)
	if(CMAKE_SIZEOF_VOID_P EQUAL 8)
		message(FATAL_ERROR "Counter-Strike 1.3 requires a 32-bit x86 (Win32) toolchain. Configure with '-A Win32' (MSVC) or use MSYS2 MINGW32.")
	endif()
	message(STATUS "Building Windows 32-bit (i686, MinGW=${MINGW}, MSVC=${MSVC}) targets")
endif()

function(cs13_apply_common_flags target_name)
	if(WIN32)
		target_compile_definitions(${target_name} PRIVATE
			WIN32
			_WIN32
			_WINDOWS
			CLIENT_WEAPONS
			_CRT_SECURE_NO_WARNINGS
			_CRT_NONSTDC_NO_DEPRECATE
		)

		if(MINGW)
			target_compile_options(${target_name} PRIVATE
				-fno-strict-aliasing
				$<$<COMPILE_LANGUAGE:C>:-std=gnu99>
				$<$<COMPILE_LANGUAGE:CXX>:-std=gnu++98;-fpermissive;-fno-exceptions;-fno-rtti;-Wno-write-strings;-Wno-invalid-offsetof;-Wno-deprecated>
			)
		elseif(MSVC)
			target_compile_options(${target_name} PRIVATE
				/permissive
				/GR-
				/EHsc
				/wd4100
				/wd4018
				/wd4244
				/wd4267
				/wd4305
				/wd4996
			)
		endif()
	else()
		target_compile_definitions(${target_name} PRIVATE
			_LINUX
			LINUX
			POSIX
			CLIENT_WEAPONS
		)

		target_compile_options(${target_name} PRIVATE
			-fPIC
			-fno-strict-aliasing
			-include "${COMPAT_HEADER}"
			$<$<COMPILE_LANGUAGE:C>:-std=gnu99>
			$<$<COMPILE_LANGUAGE:CXX>:-std=gnu++98;-fpermissive;-fno-exceptions;-fno-rtti;-Wno-write-strings;-Wno-invalid-offsetof;-Wno-deprecated>
		)
	endif()
endfunction()

# ----------------------------------------------------------------------------
# Server Library:
#   Linux: build/cstrike/dlls/cs_i386.so (target: cs_i386)
#   Win32: build-win32/cstrike/dlls/mp.dll (target: mp)
# Exact 80-file source list from sdk-decomps/dlls/mp.dsp
# (mp.def is intentionally omitted under MinGW so __declspec(dllexport)
#  auto-exports are preserved alongside -Wl,--kill-at).
# ----------------------------------------------------------------------------
set(CS13_SERVER_SOURCES
	"${SDK_DIR}/dlls/airtank.cpp"
	"${SDK_DIR}/dlls/ammo.cpp"
	"${SDK_DIR}/dlls/animating.cpp"
	"${SDK_DIR}/dlls/animation.cpp"
	"${SDK_DIR}/dlls/bmodels.cpp"
	"${SDK_DIR}/dlls/buttons.cpp"
	"${SDK_DIR}/dlls/cbase.cpp"
	"${SDK_DIR}/dlls/client.cpp"
	"${SDK_DIR}/dlls/combat.cpp"
	"${SDK_DIR}/dlls/doors.cpp"
	"${SDK_DIR}/dlls/effects.cpp"
	"${SDK_DIR}/dlls/explode.cpp"
	"${SDK_DIR}/dlls/func_break.cpp"
	"${SDK_DIR}/dlls/func_tank.cpp"
	"${SDK_DIR}/dlls/game.cpp"
	"${SDK_DIR}/dlls/gamerules.cpp"
	"${SDK_DIR}/dlls/ggrenade.cpp"
	"${SDK_DIR}/dlls/globals.cpp"
	"${SDK_DIR}/dlls/h_ai.cpp"
	"${SDK_DIR}/dlls/h_battery.cpp"
	"${SDK_DIR}/dlls/h_cycler.cpp"
	"${SDK_DIR}/dlls/h_export.cpp"
	"${SDK_DIR}/dlls/healthkit.cpp"
	"${SDK_DIR}/dlls/hintmessage.cpp"
	"${SDK_DIR}/dlls/hostage.cpp"
	"${SDK_DIR}/dlls/items.cpp"
	"${SDK_DIR}/dlls/lights.cpp"
	"${SDK_DIR}/dlls/maprules.cpp"
	"${SDK_DIR}/dlls/mortar.cpp"
	"${SDK_DIR}/dlls/mpstubb.cpp"
	"${SDK_DIR}/dlls/multiplay_gamerules.cpp"
	"${SDK_DIR}/dlls/observer.cpp"
	"${SDK_DIR}/dlls/pathcorner.cpp"
	"${SDK_DIR}/dlls/plane.cpp"
	"${SDK_DIR}/dlls/plats.cpp"
	"${SDK_DIR}/dlls/player.cpp"
	"${SDK_DIR}/pm_shared/pm_debug.c"
	"${SDK_DIR}/pm_shared/pm_math.c"
	"${SDK_DIR}/pm_shared/pm_shared.c"
	"${SDK_DIR}/dlls/singleplay_gamerules.cpp"
	"${SDK_DIR}/dlls/skill.cpp"
	"${SDK_DIR}/dlls/sound.cpp"
	"${SDK_DIR}/dlls/soundent.cpp"
	"${SDK_DIR}/dlls/spectator.cpp"
	"${SDK_DIR}/dlls/subs.cpp"
	"${SDK_DIR}/dlls/training_gamerules.cpp"
	"${SDK_DIR}/dlls/triggers.cpp"
	"${SDK_DIR}/dlls/util.cpp"
	"${SDK_DIR}/dlls/vehicle.cpp"
	"${SDK_DIR}/game_shared/voice_gamemgr.cpp"
	"${SDK_DIR}/dlls/weapons.cpp"
	"${SDK_DIR}/dlls/world.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_ak47.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_aug.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_awp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_c4.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_deagle.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_elite.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_fiveseven.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_flashbang.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_g3sg1.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_glock18.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_hegrenade.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_knife.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m249.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m3.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m4a1.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_mac10.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_mp5navy.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_p228.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_p90.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_scout.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_sg550.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_sg552.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_smokegrenade.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_tmp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_ump45.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_usp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_xm1014.cpp"
	"${SDK_DIR}/dlls/xen.cpp"
)

if(WIN32)
	set(CS13_SERVER_TARGET mp)
	set(CS13_SERVER_OUTPUT_NAME "mp")
	set(CS13_SERVER_SUFFIX ".dll")
else()
	set(CS13_SERVER_TARGET cs_i386)
	set(CS13_SERVER_OUTPUT_NAME "cs_i386")
	set(CS13_SERVER_SUFFIX ".so")
endif()

add_library(${CS13_SERVER_TARGET} SHARED ${CS13_SERVER_SOURCES})
cs13_apply_common_flags(${CS13_SERVER_TARGET})
target_compile_definitions(${CS13_SERVER_TARGET} PRIVATE VALVE_DLL)
target_include_directories(${CS13_SERVER_TARGET} PRIVATE
	"${SDK_DIR}/dlls"
	"${SDK_DIR}/dlls/wpn_shared"
	"${SDK_DIR}/engine"
	"${SDK_DIR}/common"
	"${SDK_DIR}/pm_shared"
	"${SDK_DIR}/game_shared"
)

if(WIN32)
	target_link_libraries(${CS13_SERVER_TARGET} PRIVATE kernel32 user32 advapi32)
	if(MINGW)
		target_link_options(${CS13_SERVER_TARGET} PRIVATE
			-Wl,--kill-at
			-Wl,--no-undefined
			-static
			-static-libgcc
			-static-libstdc++
		)
	elseif(MSVC)
		target_sources(${CS13_SERVER_TARGET} PRIVATE "${SDK_DIR}/dlls/mp.def")
	endif()
else()
	target_link_libraries(${CS13_SERVER_TARGET} PRIVATE dl m)
	target_link_options(${CS13_SERVER_TARGET} PRIVATE -Wl,--no-undefined)
endif()

set_target_properties(${CS13_SERVER_TARGET} PROPERTIES
	PREFIX ""
	OUTPUT_NAME "${CS13_SERVER_OUTPUT_NAME}"
	SUFFIX "${CS13_SERVER_SUFFIX}"
	LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/cstrike/dlls"
	RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/cstrike/dlls"
)

# ----------------------------------------------------------------------------
# Client Library:
#   Linux: build/cstrike/cl_dlls/client_i386.so (target: client_i386)
#   Win32: build-win32/cstrike/cl_dlls/client.dll (target: client)
# Exact 105-file source list from sdk-decomps/cl_dll/cl_dll.dsp
# ----------------------------------------------------------------------------
set(CS13_CLIENT_SOURCES
	"${SDK_DIR}/cl_dll/ev_hldm.cpp"
	"${SDK_DIR}/cl_dll/hl/hl_baseentity.cpp"
	"${SDK_DIR}/cl_dll/hl/hl_events.cpp"
	"${SDK_DIR}/cl_dll/hl/hl_objects.cpp"
	"${SDK_DIR}/cl_dll/hl/hl_weapons.cpp"
	"${SDK_DIR}/cl_dll/hud_spectator.cpp"
	"${SDK_DIR}/common/interface.cpp"
	"${SDK_DIR}/cl_dll/studio_util.cpp"
	"${SDK_DIR}/game_shared/vgui_scrollbar2.cpp"
	"${SDK_DIR}/game_shared/vgui_slider2.cpp"
	"${SDK_DIR}/game_shared/voice_status.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_ak47.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_aug.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_awp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_c4.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_deagle.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_elite.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_fiveseven.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_flashbang.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_g3sg1.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_glock18.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_hegrenade.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_knife.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m249.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m3.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_m4a1.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_mac10.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_mp5navy.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_p228.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_p90.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_scout.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_sg550.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_sg552.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_smokegrenade.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_tmp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_ump45.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_usp.cpp"
	"${SDK_DIR}/dlls/wpn_shared/wpn_xm1014.cpp"
	"${SDK_DIR}/cl_dll/ammo.cpp"
	"${SDK_DIR}/cl_dll/ammo_secondary.cpp"
	"${SDK_DIR}/cl_dll/ammohistory.cpp"
	"${SDK_DIR}/cl_dll/battery.cpp"
	"${SDK_DIR}/cl_dll/cdll_int.cpp"
	"${SDK_DIR}/cl_dll/com_weapons.cpp"
	"${SDK_DIR}/cl_dll/death.cpp"
	"${SDK_DIR}/cl_dll/demo.cpp"
	"${SDK_DIR}/cl_dll/entity.cpp"
	"${SDK_DIR}/cl_dll/ev_common.cpp"
	"${SDK_DIR}/cl_dll/events.cpp"
	"${SDK_DIR}/cl_dll/flashlight.cpp"
	"${SDK_DIR}/cl_dll/GameStudioModelRenderer.cpp"
	"${SDK_DIR}/cl_dll/geiger.cpp"
	"${SDK_DIR}/cl_dll/health.cpp"
	"${SDK_DIR}/cl_dll/hud.cpp"
	"${SDK_DIR}/cl_dll/hud_msg.cpp"
	"${SDK_DIR}/cl_dll/hud_redraw.cpp"
	"${SDK_DIR}/cl_dll/hud_servers.cpp"
	"${SDK_DIR}/cl_dll/hud_update.cpp"
	"${SDK_DIR}/cl_dll/in_camera.cpp"
	"${SDK_DIR}/cl_dll/input.cpp"
	"${SDK_DIR}/cl_dll/menu.cpp"
	"${SDK_DIR}/cl_dll/message.cpp"
	"${SDK_DIR}/cl_dll/model_check.cpp"
	"${SDK_DIR}/cl_dll/nvg.cpp"
	"${SDK_DIR}/cl_dll/parsemsg.cpp"
	"${SDK_DIR}/pm_shared/pm_debug.c"
	"${SDK_DIR}/pm_shared/pm_math.c"
	"${SDK_DIR}/pm_shared/pm_shared.c"
	"${SDK_DIR}/cl_dll/saytext.cpp"
	"${SDK_DIR}/cl_dll/status_icons.cpp"
	"${SDK_DIR}/cl_dll/statusbar.cpp"
	"${SDK_DIR}/cl_dll/StudioModelRenderer.cpp"
	"${SDK_DIR}/cl_dll/text_message.cpp"
	"${SDK_DIR}/cl_dll/train.cpp"
	"${SDK_DIR}/cl_dll/tri.cpp"
	"${SDK_DIR}/cl_dll/util.cpp"
	"${SDK_DIR}/cl_dll/vgui_BuyMenu.cpp"
	"${SDK_DIR}/game_shared/vgui_checkbutton2.cpp"
	"${SDK_DIR}/cl_dll/vgui_ClassMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_ConsolePanel.cpp"
	"${SDK_DIR}/cl_dll/vgui_ControlConfigPanel.cpp"
	"${SDK_DIR}/cl_dll/vgui_CSTeamMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_CTMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_CustomObjects.cpp"
	"${SDK_DIR}/cl_dll/vgui_EquipmentMenu.cpp"
	"${SDK_DIR}/game_shared/vgui_grid.cpp"
	"${SDK_DIR}/game_shared/vgui_helpers.cpp"
	"${SDK_DIR}/cl_dll/vgui_int.cpp"
	"${SDK_DIR}/game_shared/vgui_listbox.cpp"
	"${SDK_DIR}/game_shared/vgui_loadtga.cpp"
	"${SDK_DIR}/cl_dll/vgui_MachineGunMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_MOTDWindow.cpp"
	"${SDK_DIR}/cl_dll/vgui_PistolMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_RifleMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_SchemeManager.cpp"
	"${SDK_DIR}/cl_dll/vgui_ScorePanel.cpp"
	"${SDK_DIR}/cl_dll/vgui_ServerBrowser.cpp"
	"${SDK_DIR}/cl_dll/vgui_ShotgunMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_SMGMenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_TeamFortressViewport.cpp"
	"${SDK_DIR}/cl_dll/vgui_teammenu.cpp"
	"${SDK_DIR}/cl_dll/vgui_TerroristMenu.cpp"
	"${SDK_DIR}/cl_dll/view.cpp"
	"${SDK_DIR}/game_shared/voice_banmgr.cpp"
)

if(WIN32 OR CS13_INCLUDE_WIN32_INPUT)
	list(APPEND CS13_CLIENT_SOURCES "${SDK_DIR}/cl_dll/inputw32.cpp")
endif()

if(WIN32)
	set(CS13_CLIENT_TARGET client)
	set(CS13_CLIENT_OUTPUT_NAME "client")
	set(CS13_CLIENT_SUFFIX ".dll")
else()
	set(CS13_CLIENT_TARGET client_i386)
	set(CS13_CLIENT_OUTPUT_NAME "client_i386")
	set(CS13_CLIENT_SUFFIX ".so")
endif()

add_library(${CS13_CLIENT_TARGET} SHARED ${CS13_CLIENT_SOURCES})
cs13_apply_common_flags(${CS13_CLIENT_TARGET})
target_compile_definitions(${CS13_CLIENT_TARGET} PRIVATE CLIENT_DLL)
target_include_directories(${CS13_CLIENT_TARGET} PRIVATE
	"${SDK_DIR}/cl_dll"
	"${SDK_DIR}/cl_dll/hl"
	"${SDK_DIR}/utils/vgui/include"
	"${SDK_DIR}/engine"
	"${SDK_DIR}/common"
	"${SDK_DIR}/pm_shared"
	"${SDK_DIR}/dlls"
	"${SDK_DIR}/dlls/wpn_shared"
	"${SDK_DIR}/game_shared"
)

if(WIN32)
	target_link_libraries(${CS13_CLIENT_TARGET} PRIVATE wsock32 winmm user32 gdi32 kernel32)
	if(MINGW)
		target_link_options(${CS13_CLIENT_TARGET} PRIVATE
			-static
			-static-libgcc
			-static-libstdc++
		)
	endif()
else()
	target_link_libraries(${CS13_CLIENT_TARGET} PRIVATE dl m)
endif()

set_target_properties(${CS13_CLIENT_TARGET} PROPERTIES
	PREFIX ""
	OUTPUT_NAME "${CS13_CLIENT_OUTPUT_NAME}"
	SUFFIX "${CS13_CLIENT_SUFFIX}"
	LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/cstrike/cl_dlls"
	RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/cstrike/cl_dlls"
)

# Optional hook for Milestone 2 (FreeVGUI integration)
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/freevgui.cmake" OPTIONAL)
