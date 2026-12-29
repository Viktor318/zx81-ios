/* zx81_ios.h: The engine as the iPad application sees it
   Copyright (c) 2026 Viktor (GitHub: Viktor318)

   This program is free software; you can redistribute it and/or modify
   it under the terms of the GNU General Public License as published by
   the Free Software Foundation; either version 3 of the License, or
   (at your option) any later version.

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details.

   You should have received a copy of the GNU General Public License
   along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

#ifndef ZX81_IOS_H
#define ZX81_IOS_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* The engine runs on a thread of its own. Every function here may be called
   from any thread: requests go into a queue, which the engine thread empties
   between two frames, and the picture and the events are copied out. */

#define ZX81_IOS_WIDTH 320
#define ZX81_IOS_HEIGHT 240

/* Starts a ZX81 with 16K; returns 1 if it runs already. Can be started again
   after zx81_ios_stop(). */
int zx81_ios_start( void );
/* Stops the engine and waits for its thread */
void zx81_ios_stop( void );

/* A key of the ZX81: its half row of the keyboard (the address line, 0 to 7)
   times 8 and its place there (the data line, 0 to 4). A key pressed and
   released quickly is held for some frames, and the next one waits a little,
   so that the ZX81 sees both. */
#define ZX81_IOS_KEYS 64
void zx81_ios_key( int key, int pressed );
void zx81_ios_release_all( void );

/* Loads and starts a program: .p, .81, .tzx or .t81 */
void zx81_ios_open( const char *path );
/* Switches the machine off and on */
void zx81_ios_reset( void );
void zx81_ios_set_paused( int paused );

/* How many frames were run so far; doesn't change while it is paused */
unsigned int zx81_ios_frames( void );
/* Waits until every request so far was carried out; returns 1 if that took
   longer than the time given */
int zx81_ios_wait( int milliseconds );

/* Copies the picture (0xffRRGGBB pixels, ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT
   of them) if it isn't the one of *serial; returns whether it did */
int zx81_ios_copy_frame( uint32_t *pixels, unsigned int *serial );

/* The sound: 16 bit, left and right. A ZX81 has none of its own; this is the
   ZON X-81 sound box. Copies the next frames; never waits, and what isn't
   there yet is silent. Only one thread may call it at a time, and it can be
   one that has to be on time, like that of the audio output. */
#define ZX81_IOS_SOUND_RATE 44100
void zx81_ios_read_sound( int16_t *samples, size_t frames );

typedef enum zx81_ios_event {
  ZX81_IOS_EVENT_NONE,
  ZX81_IOS_EVENT_UNREADABLE,	/* the file couldn't be read */
  ZX81_IOS_EVENT_NOT_PROGRAM,	/* it isn't a program of the ZX81 */
  ZX81_IOS_EVENT_TOO_LARGE,	/* it doesn't fit in 16K */
  ZX81_IOS_EVENT_FAILED		/* the machine couldn't be started */
} zx81_ios_event;
/* The next event, or ZX81_IOS_EVENT_NONE */
zx81_ios_event zx81_ios_poll_event( void );

/* The version of the core, for the About window */
const char *zx81_ios_core_version( void );

#ifdef __cplusplus
}
#endif

#endif			/* #ifndef ZX81_IOS_H */
