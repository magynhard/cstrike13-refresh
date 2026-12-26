# FreeVGUI integration for Milestone 2 (client_i386.so on Linux, client.dll on MinGW Win32)

set(FREEVGUI_DIR "${CMAKE_CURRENT_SOURCE_DIR}/external/freevgui")
set(XASH_HEADERS_DIR "${CMAKE_CURRENT_SOURCE_DIR}/external/xash3d-fwgs-headers")

if(NOT EXISTS "${FREEVGUI_DIR}/vgui.cpp" OR NOT EXISTS "${XASH_HEADERS_DIR}/vgui_api.h")
	message(FATAL_ERROR "Missing external/freevgui or external/xash3d-fwgs-headers")
endif()

file(GLOB FREEVGUI_CORE_SOURCES
	"${FREEVGUI_DIR}/*.cpp"
	"${FREEVGUI_DIR}/controls/*.cpp"
	"${FREEVGUI_DIR}/platform/common/*.cpp"
	"${FREEVGUI_DIR}/platform/xash3d-fwgs/*.cpp"
)

if(WIN32)
	file(GLOB FREEVGUI_PLAT_SOURCES "${FREEVGUI_DIR}/platform/win32/*.cpp")

	add_library(freevgui STATIC ${FREEVGUI_CORE_SOURCES} ${FREEVGUI_PLAT_SOURCES})
	target_compile_definitions(freevgui PRIVATE INTERNAL_VGUI_SUPPORT)
	target_include_directories(freevgui PRIVATE "${FREEVGUI_DIR}" "${XASH_HEADERS_DIR}")
	target_compile_features(freevgui PRIVATE cxx_std_11)
	if(NOT MSVC)
		target_compile_options(freevgui PRIVATE -fno-strict-aliasing)
	endif()
	target_link_libraries(freevgui PRIVATE gdi32 user32)

	target_compile_definitions(${CS13_CLIENT_TARGET} PRIVATE INTERNAL_VGUI_SUPPORT)
	target_link_libraries(${CS13_CLIENT_TARGET} PRIVATE freevgui)
	if(MINGW)
		target_link_options(${CS13_CLIENT_TARGET} PRIVATE
			-Wl,-u,_GetVGUISupportAPI
			-Wl,-u,_InitVGUISupportAPI
			-Wl,--no-undefined
		)
	elseif(MSVC)
		target_link_options(${CS13_CLIENT_TARGET} PRIVATE
			/INCLUDE:_GetVGUISupportAPI
			/INCLUDE:_InitVGUISupportAPI
		)
	endif()
else()
	file(GLOB FREEVGUI_PLAT_SOURCES "${FREEVGUI_DIR}/platform/posix/*.cpp")

	add_library(vgui SHARED ${FREEVGUI_CORE_SOURCES} ${FREEVGUI_PLAT_SOURCES})
	target_include_directories(vgui PRIVATE "${FREEVGUI_DIR}" "${XASH_HEADERS_DIR}")
	target_compile_features(vgui PRIVATE cxx_std_11)
	target_compile_options(vgui PRIVATE -fPIC -fno-strict-aliasing)
	target_link_options(vgui PRIVATE -Wl,-soname,vgui.so -Wl,--no-undefined)

	set_target_properties(vgui PROPERTIES
		PREFIX ""
		OUTPUT_NAME "vgui"
		SUFFIX ".so"
		LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
		BUILD_RPATH "$ORIGIN"
		INSTALL_RPATH "$ORIGIN"
	)

	target_link_libraries(${CS13_CLIENT_TARGET} PRIVATE vgui)
	target_link_options(${CS13_CLIENT_TARGET} PRIVATE -Wl,--no-undefined)
	set_target_properties(${CS13_CLIENT_TARGET} PROPERTIES
		BUILD_RPATH "$ORIGIN/../.."
		INSTALL_RPATH "$ORIGIN/../.."
	)
endif()
