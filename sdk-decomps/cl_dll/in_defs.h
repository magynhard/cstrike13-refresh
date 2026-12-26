//========= Copyright © 1996-2001, Valve LLC, All rights reserved. ============
//
// Purpose: 
//
// $NoKeywords: $
//=============================================================================

#if !defined( IN_DEFSH )
#define IN_DEFSH
#pragma once

// up / down
#define	PITCH	0
// left / right
#define	YAW		1
// fall over
#define	ROLL	2 

#define DLLEXPORT __declspec( dllexport )

#ifndef _WIN32
BOOL CS13_GetCursorPos( POINT *pt );
BOOL CS13_SetCursorPos( int x, int y );
void CS13_ResetCursorTracking( void );
#endif

#endif