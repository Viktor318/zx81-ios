/* zx81_ios.c: The engine thread of the iPad application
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

#include <pthread.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>

#include "libretro.h"
#include "z80.h"
#include "zx81_ios.h"

#define QUEUE_SIZE 512
#define EVENT_COUNT 16
#define FRAME_NANOSECONDS 20000000LL	/* 50 frames a second */

/* The shortest key press, and the shortest time without a key before the
   next one, in frames: the ROM of the ZX81 misses keys if these are less
   than 2 and 4 */
#define KEY_HOLD_FRAMES 3
#define KEY_GAP_FRAMES 4
#define KEY_SHIFT 0
/* How long after the last wait for a key typing is still expected: the ROM
   has something to do after most keys, and it lists the program after a
   line of BASIC */
#define TYPING_FRAMES 50

/* The sound waiting for the output, in frames (left and right): the machine
   makes 882 of them in each of its own frames. It begins with three of these,
   so that a late one can't be heard, and what is more than six is too late. */
#define SOUND_SIZE 8192		/* a power of 2 */
#define SOUND_BEGIN ( 3 * 882 )
#define SOUND_MOST ( 6 * 882 )

#define FILE_MOST 0x100000
/* A .p file is the memory from the system variables (16393) on, with 16K at
   most up to 32767; the variables themselves are 116 bytes */
#define P_LEAST 116
#define P_MOST ( 32768 - 16393 )

/* 81/zx81/zx81.c: the rows of the keyboard, a bit for each pressed key */
extern uint8_t ZXKeyboard[8];
/* The memory, and the processor (81/z80/z80.h) */
extern uint8_t memory[];
extern z80_t z80;
/* 81/sound/sound.c */
extern void sound_ay_reset( void );
/* src/version.c */
extern const char *eo_githash;

typedef enum command_type {
  COMMAND_KEY, COMMAND_RELEASE_ALL, COMMAND_OPEN, COMMAND_RESET,
  COMMAND_PAUSE, COMMAND_STOP
} command_type;

typedef struct command {
  command_type type;
  int value, pressed;
  char *text;
} command;

/* Everything up to the next comment is protected by this lock */
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t wake = PTHREAD_COND_INITIALIZER;
static pthread_cond_t idle = PTHREAD_COND_INITIALIZER;
static command queue[ QUEUE_SIZE ];
static size_t queue_start, queue_length;
static int command_running;
static zx81_ios_event events[ EVENT_COUNT ];
static size_t event_start, event_length;
static uint32_t picture[ ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT ];
static unsigned int picture_serial;

/* The engine thread writes, the audio output reads: neither may wait for the
   other, so there is no lock. The positions only grow. */
static int16_t sound[ SOUND_SIZE ][2];
static _Atomic unsigned int sound_written, sound_read;
static int sound_runs;		/* only for the output */

static pthread_t thread;
static int started;
static _Atomic unsigned int frames_run;

/* Only for the engine thread */
static unsigned int frame;
static unsigned char down[ ZX81_IOS_KEYS ];
static unsigned int pressed_at[ ZX81_IOS_KEYS ];
static int keys_down;		/* without SHIFT */
static unsigned int released_at;
static int typing;		/* since a wait for a key */
static unsigned int waited_at;
static int loaded;
static uint32_t colours[ 65536 ];

static void
post_event( zx81_ios_event type )
{
  pthread_mutex_lock( &lock );
  if( event_length < EVENT_COUNT )
    events[ ( event_start + event_length++ ) % EVENT_COUNT ] = type;
  pthread_mutex_unlock( &lock );
}

zx81_ios_event
zx81_ios_poll_event( void )
{
  zx81_ios_event type = ZX81_IOS_EVENT_NONE;

  pthread_mutex_lock( &lock );
  if( event_length ) {
    type = events[ event_start ];
    event_start = ( event_start + 1 ) % EVENT_COUNT;
    event_length--;
  }
  pthread_mutex_unlock( &lock );

  return type;
}

static void
post( command_type type, int value, int pressed, const char *text )
{
  pthread_mutex_lock( &lock );
  if( started && queue_length < QUEUE_SIZE ) {
    command *next = &queue[ ( queue_start + queue_length++ ) % QUEUE_SIZE ];
    next->type = type;
    next->value = value;
    next->pressed = pressed;
    next->text = text ? strdup( text ) : NULL;
    pthread_cond_signal( &wake );
  }
  pthread_mutex_unlock( &lock );
}

void
zx81_ios_key( int key, int pressed )
{
  if( key >= 0 && key < ZX81_IOS_KEYS && ( key & 7 ) < 5 )
    post( COMMAND_KEY, key, !!pressed, NULL );
}

void zx81_ios_release_all( void ) { post( COMMAND_RELEASE_ALL, 0, 0, NULL ); }
void zx81_ios_open( const char *path ) { post( COMMAND_OPEN, 0, 0, path ); }
void zx81_ios_reset( void ) { post( COMMAND_RESET, 0, 0, NULL ); }
void zx81_ios_set_paused( int paused )
  { post( COMMAND_PAUSE, !!paused, 0, NULL ); }

unsigned int
zx81_ios_frames( void )
{
  return atomic_load( &frames_run );
}

const char*
zx81_ios_core_version( void )
{
  static char text[ 16 ];

  snprintf( text, sizeof( text ), "%.8s", eo_githash );
  return text;
}

int
zx81_ios_wait( int milliseconds )
{
  struct timespec end;
  int error = 0;

  clock_gettime( CLOCK_REALTIME, &end );
  end.tv_sec += milliseconds / 1000;
  end.tv_nsec += ( milliseconds % 1000 ) * 1000000L;
  if( end.tv_nsec >= 1000000000L ) {
    end.tv_sec++;
    end.tv_nsec -= 1000000000L;
  }

  pthread_mutex_lock( &lock );
  while( ( queue_length || command_running ) && !error )
    error = pthread_cond_timedwait( &idle, &lock, &end );
  pthread_mutex_unlock( &lock );

  return !!error;
}

int
zx81_ios_copy_frame( uint32_t *pixels, unsigned int *serial )
{
  int changed;

  pthread_mutex_lock( &lock );
  changed = picture_serial != *serial;
  if( changed ) {
    memcpy( pixels, picture, sizeof( picture ) );
    *serial = picture_serial;
  }
  pthread_mutex_unlock( &lock );

  return changed;
}

/* What the core asks of its host (see libretro.h) */

static bool
environment( unsigned command, void *data )
{
  struct retro_variable *variable = data;

  switch( command ) {
  case RETRO_ENVIRONMENT_GET_VARIABLE:
    /* Without an answer the setting has its default. The sound box is there
       in every machine: it does nothing until a program uses its ports. */
    if( strcmp( variable->key, "81_sound" ) ) return false;
    variable->value = "Zon X-81";
    return true;
  case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
    return *(const enum retro_pixel_format*)data == RETRO_PIXEL_FORMAT_RGB565;
  case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE:
    *(bool*)data = false;
    return true;
  }
  return false;
}

static void
show_picture( const void *data, unsigned width, unsigned height, size_t pitch )
{
  static uint32_t now[ ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT ];
  unsigned x, y;

  if( !data || width != ZX81_IOS_WIDTH || height != ZX81_IOS_HEIGHT ) return;

  for( y = 0; y < height; y++ ) {
    const uint16_t *line =
      (const uint16_t*)( (const unsigned char*)data + y * pitch );
    for( x = 0; x < width; x++ )
      now[ y * ZX81_IOS_WIDTH + x ] = colours[ line[x] ];
  }

  pthread_mutex_lock( &lock );
  /* Only a changed picture has to be drawn again on the iPad; 0 is the
     picture that nobody has seen yet */
  if( !picture_serial || memcmp( now, picture, sizeof( picture ) ) ) {
    memcpy( picture, now, sizeof( picture ) );
    if( !++picture_serial ) picture_serial = 1;
  }
  pthread_mutex_unlock( &lock );
}

static size_t
play_sound( const int16_t *data, size_t frames )
{
  unsigned int written = atomic_load( &sound_written );
  unsigned int waiting = written - atomic_load( &sound_read );
  size_t i;

  /* Nobody listens */
  if( waiting + frames > SOUND_SIZE ) return frames;

  for( i = 0; i < frames; i++ )
    memcpy( sound[ ( written + i ) % SOUND_SIZE ], data + 2 * i,
            sizeof( sound[0] ) );
  atomic_store( &sound_written, written + (unsigned int)frames );
  return frames;
}

void
zx81_ios_read_sound( int16_t *samples, size_t frames )
{
  unsigned int next = atomic_load( &sound_read );
  unsigned int waiting = atomic_load( &sound_written ) - next;
  size_t i, count = 0;

  /* The clocks of the machine and of the output are never quite the same */
  if( waiting > SOUND_MOST ) {
    next += waiting - SOUND_BEGIN;
    waiting = SOUND_BEGIN;
  }
  if( waiting >= SOUND_BEGIN ) sound_runs = 1;
  if( sound_runs ) {
    count = frames < waiting ? frames : waiting;
    for( i = 0; i < count; i++ )
      memcpy( samples + 2 * i, sound[ ( next + i ) % SOUND_SIZE ],
              sizeof( sound[0] ) );
    if( count < frames ) sound_runs = 0;
  }
  memset( samples + 2 * count, 0, ( frames - count ) * sizeof( sound[0] ) );
  atomic_store( &sound_read, next + (unsigned int)count );
}

/* The keys are set in the matrix of the machine: the core's own table of PC
   keys has no SHIFT with the full stop */
static void poll_input( void ) {}

static int16_t
read_input( unsigned port, unsigned device, unsigned index, unsigned id )
{
  (void)port; (void)device; (void)index; (void)id;
  return 0;
}

static void
prepare_core( void )
{
  int i;

  for( i = 0; i < 65536; i++ ) {
    uint32_t red = i >> 11, green = ( i >> 5 ) & 63, blue = i & 31;
    colours[i] = 0xff000000 | ( red * 255 / 31 ) << 16 |
                 ( green * 255 / 63 ) << 8 | blue * 255 / 31;
  }

  retro_set_environment( environment );
  retro_set_video_refresh( show_picture );
  retro_set_audio_sample_batch( play_sound );
  retro_set_input_poll( poll_input );
  retro_set_input_state( read_input );
}

static void
release_all( void )
{
  memset( down, 0, sizeof( down ) );
  memset( ZXKeyboard, 0, 8 );
  if( keys_down ) released_at = frame;
  keys_down = 0;
}

/* Without data the machine starts with BASIC */
static void
start_machine( const void *data, size_t size )
{
  struct retro_game_info game = { NULL, "", 0, NULL };

  if( loaded ) {
    retro_unload_game();
    retro_deinit();
    loaded = 0;
  }
  if( data ) {
    game.data = data;
    game.size = size;
  }
  retro_init();
  loaded = retro_load_game( &game );
  /* The sound chip keeps its registers, and with them the last note */
  sound_ay_reset();
  if( !loaded ) post_event( ZX81_IOS_EVENT_FAILED );
  release_all();
}

static zx81_ios_event
check_program( const unsigned char *data, size_t size )
{
  if( size >= 8 && !memcmp( data, "ZXTape!\032", 8 ) )
    return ZX81_IOS_EVENT_NONE;
  if( size >= 4 && !memcmp( data, "EO81", 4 ) ) return ZX81_IOS_EVENT_NONE;

  /* The first byte is the version of the system variables: 0 */
  if( size < P_LEAST || data[0] ) return ZX81_IOS_EVENT_NOT_PROGRAM;
  return size > P_MOST ? ZX81_IOS_EVENT_TOO_LARGE : ZX81_IOS_EVENT_NONE;
}

static void
open_file( const char *path )
{
  zx81_ios_event problem;
  unsigned char *data;
  size_t size;
  FILE *file = fopen( path, "rb" );

  if( !file ) {
    post_event( ZX81_IOS_EVENT_UNREADABLE );
    return;
  }
  data = malloc( FILE_MOST );
  size = data ? fread( data, 1, FILE_MOST, file ) : 0;
  if( !data || ferror( file ) ) problem = ZX81_IOS_EVENT_UNREADABLE;
  else problem = check_program( data, size );
  /* A tape that isn't here to its end */
  if( !problem && size == FILE_MOST ) problem = ZX81_IOS_EVENT_TOO_LARGE;
  fclose( file );

  /* What runs now goes on if the new one can't be loaded */
  if( problem ) post_event( problem );
  else start_machine( data, size );	/* the core has a copy of it */
  free( data );
}

static void
set_key( int key, int pressed )
{
  if( down[ key ] == pressed ) return;
  down[ key ] = pressed;
  if( pressed ) {
    ZXKeyboard[ key >> 3 ] |= 1 << ( key & 7 );
    pressed_at[ key ] = frame;
  } else {
    ZXKeyboard[ key >> 3 ] &= ~( 1 << ( key & 7 ) );
  }
  if( key != KEY_SHIFT ) {
    keys_down += pressed ? 1 : -1;
    if( !keys_down ) released_at = frame;
  }
}

/* Does the ROM wait for a key now? That is where BASIC lines and the answers
   of INPUT are typed. The loop is at 0x04cf; most of the time an interrupt
   draws the picture meanwhile, with that address on the stack. */
static int
waits_for_key( void )
{
  int i, stack = z80.sp.w;

  if( z80.pc.w >= 0x04cf && z80.pc.w <= 0x04d1 ) return 1;
  for( i = 0; i < 16; i += 2 ) {
    int address = memory[ ( stack + i ) & 0xffff ] |
                  memory[ ( stack + i + 1 ) & 0xffff ] << 8;
    if( address == 0x04cf || address == 0x04d1 ) return 1;
  }
  return 0;
}

static int
release_others( void )
{
  int key;

  for( key = 1; key < ZX81_IOS_KEYS; key++ )
    if( down[ key ] ) {
      if( frame - pressed_at[ key ] < KEY_HOLD_FRAMES ) return 1;
      set_key( key, 0 );
    }
  return 0;
}

/* Does the ZX81 need more time for what was done last? */
static int
too_early( const command *next )
{
  int waits;

  if( next->type != COMMAND_KEY || next->pressed == down[ next->value ] )
    return 0;
  if( !next->pressed && frame - pressed_at[ next->value ] < KEY_HOLD_FRAMES )
    return 1;

  /* Programs that read the keyboard themselves get every key at once, also
     several together */
  waits = waits_for_key();
  if( waits ) {
    typing = 1;
    waited_at = frame;
  } else if( frame - waited_at > TYPING_FRAMES ) {
    typing = 0;
  }
  if( !typing ) return 0;

  /* Typing: the ROM takes one key at a time, so one that is still down ends
     when the next comes, and also when SHIFT changes, or it would be
     another character */
  if( ( next->pressed || next->value == KEY_SHIFT ) && keys_down &&
      release_others() ) return 1;
  if( next->value == KEY_SHIFT || !next->pressed ) return 0;
  return !waits || frame - released_at < KEY_GAP_FRAMES;
}

/* Returns 1 to stop */
static int
run_command( const command *next, int *paused )
{
  switch( next->type ) {
  case COMMAND_KEY: set_key( next->value, next->pressed ); break;
  case COMMAND_RELEASE_ALL: release_all(); break;
  case COMMAND_OPEN: open_file( next->text ); break;
  case COMMAND_RESET: start_machine( NULL, 0 ); break;
  case COMMAND_PAUSE: *paused = next->value; break;
  case COMMAND_STOP: return 1;
  }
  return 0;
}

/* Runs the requests in the queue; waits for one while it is paused.
   Returns 1 to stop */
static int
run_commands( int *paused )
{
  while( 1 ) {
    command next;
    int stop;

    pthread_mutex_lock( &lock );
    while( !queue_length && *paused ) pthread_cond_wait( &wake, &lock );
    if( !queue_length ||
        ( !*paused && too_early( &queue[ queue_start ] ) ) ) {
      pthread_mutex_unlock( &lock );
      return 0;
    }
    next = queue[ queue_start ];
    queue_start = ( queue_start + 1 ) % QUEUE_SIZE;
    queue_length--;
    command_running = 1;
    pthread_mutex_unlock( &lock );

    stop = run_command( &next, paused );
    free( next.text );

    pthread_mutex_lock( &lock );
    command_running = 0;
    if( !queue_length ) pthread_cond_broadcast( &idle );
    pthread_mutex_unlock( &lock );
    if( stop ) return 1;
  }
}

static long long
now( void )
{
  struct timespec time;

  clock_gettime( CLOCK_MONOTONIC, &time );
  return time.tv_sec * 1000000000LL + time.tv_nsec;
}

static void*
engine_thread( void *unused )
{
  long long next;
  int paused = 0;
  (void)unused;

#ifdef __APPLE__
  pthread_setname_np( "ZX81" );
  pthread_set_qos_class_self_np( QOS_CLASS_USER_INTERACTIVE, 0 );
#endif

  prepare_core();
  frame = KEY_GAP_FRAMES;
  start_machine( NULL, 0 );

  next = now();
  while( !run_commands( &paused ) ) {
    long long left;

    if( loaded ) retro_run();
    frame++;
    atomic_fetch_add( &frames_run, 1 );

    next += FRAME_NANOSECONDS;
    left = next - now();
    /* After a pause there is nothing to catch up with */
    if( left < -5 * FRAME_NANOSECONDS ) next = now();
    else if( left > 0 ) {
      struct timespec rest = { left / 1000000000LL, left % 1000000000LL };
      nanosleep( &rest, NULL );
    }
  }

  if( loaded ) {
    retro_unload_game();
    retro_deinit();
    loaded = 0;
  }
  return NULL;
}

int
zx81_ios_start( void )
{
  pthread_attr_t attributes;
  int error;

  if( started ) return 1;

  /* Nothing may be left of the machine before this one */
  while( queue_length ) {
    free( queue[ queue_start ].text );
    queue_start = ( queue_start + 1 ) % QUEUE_SIZE;
    queue_length--;
  }
  event_length = 0;
  picture_serial = 0;
  atomic_store( &sound_read, atomic_load( &sound_written ) );
  sound_runs = 0;

  /* The default stack of a secondary thread is only 512 KB on iOS */
  pthread_attr_init( &attributes );
  pthread_attr_setstacksize( &attributes, 4 * 1024 * 1024 );
  started = 1;
  error = pthread_create( &thread, &attributes, engine_thread, NULL );
  pthread_attr_destroy( &attributes );
  if( error ) started = 0;
  return error;
}

void
zx81_ios_stop( void )
{
  if( !started ) return;
  post( COMMAND_STOP, 0, 0, NULL );
  pthread_join( thread, NULL );
  started = 0;
}
