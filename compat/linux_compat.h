#ifndef CS13_LINUX_COMPAT_H
#define CS13_LINUX_COMPAT_H

/*
 * Force-included compatibility header for compiling FWGS/sdk-decomps
 * Counter-Strike 1.3 (commit ffb6e62) on 32-bit Linux (i386, -m32).
 *
 * Must stay valid in both C (pm_shared/*.c) and C++ (*.cpp) translation units.
 */

#ifndef _WIN32

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <sys/types.h>
#include <stddef.h>
#include <stdint.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <ctype.h>
#include <limits.h>
#include <math.h>
#include <unistd.h>
#include <errno.h>

/* --------------------------------------------------------------------------
 * Calling conventions & MSVC attribute keywords
 * On Linux i386, GoldSrc / Xash3D-FWGS uses the standard cdecl ABI.
 * -------------------------------------------------------------------------- */
#ifndef __cdecl
#define __cdecl
#endif
#ifndef _cdecl
#define _cdecl
#endif
#ifndef __stdcall
#define __stdcall
#endif
#ifndef _stdcall
#define _stdcall
#endif
#ifndef __fastcall
#define __fastcall
#endif
#ifndef _fastcall
#define _fastcall
#endif
#ifndef WINAPI
#define WINAPI
#endif
#ifndef APIENTRY
#define APIENTRY
#endif
#ifndef CALLBACK
#define CALLBACK
#endif
#ifndef PASCAL
#define PASCAL
#endif

/* Audit of sdk-decomps @ ffb6e62 confirmed __declspec/_declspec is only used
 * for dllexport/dllimport (never naked/align/noreturn). */
#define CS13_EXPORT __attribute__((visibility("default")))
#ifndef __declspec
#define __declspec(x) __attribute__((visibility("default")))
#endif
#ifndef _declspec
#define _declspec(x) __attribute__((visibility("default")))
#endif

/* GCC/Clang already accept __inline; keep explicit fallback for strict modes. */
#ifndef __inline
#define __inline inline
#endif

/* --------------------------------------------------------------------------
 * MSVC CRT / POSIX string & memory shims
 * -------------------------------------------------------------------------- */
#ifndef stricmp
#define stricmp strcasecmp
#endif
#ifndef _stricmp
#define _stricmp strcasecmp
#endif
#ifndef strcmpi
#define strcmpi strcasecmp
#endif
#ifndef strnicmp
#define strnicmp strncasecmp
#endif
#ifndef _strnicmp
#define _strnicmp strncasecmp
#endif
#ifndef _snprintf
#define _snprintf snprintf
#endif
#ifndef _vsnprintf
#define _vsnprintf vsnprintf
#endif
#ifndef _strdup
#define _strdup strdup
#endif
#ifndef _unlink
#define _unlink unlink
#endif
#ifndef ZeroMemory
#define ZeroMemory(dst, sz) memset((dst), 0, (sz))
#endif
#ifndef CopyMemory
#define CopyMemory(dst, src, sz) memcpy((dst), (src), (sz))
#endif

/* game_shared/voice_status.cpp calls non-standard strupr(). */
static inline char *cs13_strupr(char *s)
{
    char *p;
    for (p = s; p && *p; ++p)
        *p = (char)toupper((unsigned char)*p);
    return s;
}
#ifndef strupr
#define strupr(s) cs13_strupr(s)
#endif
#ifndef _strupr
#define _strupr(s) cs13_strupr(s)
#endif

static inline char *cs13_strlwr(char *s)
{
    char *p;
    for (p = s; p && *p; ++p)
        *p = (char)tolower((unsigned char)*p);
    return s;
}
#ifndef strlwr
#define strlwr(s) cs13_strlwr(s)
#endif
#ifndef _strlwr
#define _strlwr(s) cs13_strlwr(s)
#endif

/* dlls/extdll.h defines itoa(a,b,c) on !_WIN32; guard to avoid redefinition. */
#ifndef itoa
#define itoa(a, b, c) sprintf((b), "%d", (a))
#endif

/* Path limits (cl_dll/model_check.cpp uses _MAX_PATH). */
#ifndef _MAX_PATH
#define _MAX_PATH PATH_MAX
#endif
#ifndef MAX_PATH
#define MAX_PATH PATH_MAX
#endif

/* --------------------------------------------------------------------------
 * Windows base types (avoid colliding with BYTE/ULONG in dlls/extdll.h,
 * ulong in utils/vgui/include/VGUI.h, and wrect_t in cl_dll/wrect.h).
 * -------------------------------------------------------------------------- */
#ifndef FALSE
#define FALSE 0
#endif
#ifndef TRUE
#define TRUE 1
#endif

typedef int           BOOL;
typedef uint16_t      WORD;
typedef uint32_t      DWORD;
typedef unsigned int  UINT;
typedef int32_t       LONG;
typedef void         *LPVOID;
typedef const char   *LPCSTR;
typedef char         *LPSTR;
typedef void         *HANDLE;
typedef void         *HINSTANCE;
typedef void         *HMODULE;
typedef void         *HWND;
typedef void         *HDC;
typedef void         *HGLRC;
typedef intptr_t      WPARAM;
typedef intptr_t      LPARAM;
typedef intptr_t      LRESULT;
typedef uint32_t      COLORREF;

typedef struct cs13_point_s
{
    int32_t x;
    int32_t y;
} POINT;

typedef struct cs13_rect_s
{
    int32_t left;
    int32_t top;
    int32_t right;
    int32_t bottom;
} RECT;

#ifndef RGB
#define RGB(r, g, b) ((COLORREF)(((unsigned char)(r)) | ((uint32_t)((unsigned char)(g)) << 8) | ((uint32_t)((unsigned char)(b)) << 16)))
#endif

/* --------------------------------------------------------------------------
 * min / max macros
 * Audit confirmed <algorithm> / std::min / std::max are unused in sdk-decomps.
 * Matches dlls/extdll.h guards to avoid macro redefinition warnings.
 * -------------------------------------------------------------------------- */
#ifndef max
#define max(a, b) (((a) > (b)) ? (a) : (b))
#endif
#ifndef min
#define min(a, b) (((a) < (b)) ? (a) : (b))
#endif

#endif /* !_WIN32 */

#endif /* CS13_LINUX_COMPAT_H */
