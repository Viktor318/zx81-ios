/* engine.c: The engine without the iPad: types, loads programs, and checks
   what is on the picture of the ZX81. See test.sh. */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "zx81_ios.h"

/* 81/zx81/zx81.c */
extern uint8_t memory[];

static uint32_t pixels[ ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT ];
static unsigned int serial;
static const char *folder;
static int failures;

/* The half rows of the keyboard; ^ is SHIFT, \n NEW LINE, _ SPACE */
static const char *const rows[8] = {
  "^zxcv", "asdfg", "qwert", "12345", "09876", "poiuy", "\nlkjh", "_.mnb"
};

static int
key_of( char character )
{
  int row;

  for( row = 0; row < 8; row++ ) {
    const char *place = strchr( rows[ row ], character );
    if( place ) return row * 8 + (int)( place - rows[ row ] );
  }
  fprintf( stderr, "no key for %c\n", character );
  exit( 1 );
}

static void
frames( unsigned int count )
{
  unsigned int from = zx81_ios_frames();
  while( zx81_ios_frames() - from < count ) usleep( 2000 );
}

static void
picture( const char *name )
{
  char path[ 1024 ];
  FILE *file;
  int i;

  zx81_ios_copy_frame( pixels, &serial );
  snprintf( path, sizeof( path ), "%s/%s.ppm", folder, name );
  file = fopen( path, "wb" );
  fprintf( file, "P6 %d %d 255\n", ZX81_IOS_WIDTH, ZX81_IOS_HEIGHT );
  for( i = 0; i < ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT; i++ ) {
    fputc( pixels[i] >> 16 & 255, file );
    fputc( pixels[i] >> 8 & 255, file );
    fputc( pixels[i] & 255, file );
  }
  fclose( file );
}

/* As fast as they come, without any waiting: ^ is held for the next key */
static void
type( const char *text )
{
  int shift = 0;

  for( ; *text; text++ ) {
    int key = key_of( *text );
    if( *text == '^' ) {
      zx81_ios_key( key, 1 );
      shift = 1;
      continue;
    }
    zx81_ios_key( key, 1 );
    zx81_ios_key( key, 0 );
    if( shift ) zx81_ios_key( key_of( '^' ), 0 );
    shift = 0;
  }
  if( zx81_ios_wait( 20000 ) ) { puts( "FAILED: the queue is stuck" ); exit( 1 ); }
}

/* How many black pixels there are in the 8 x 8 places of a line of the
   ZX81 (24 lines of 32 characters): enough to tell texts apart */
static int
black( int line )
{
  int x, y, count = 0;

  zx81_ios_copy_frame( pixels, &serial );
  for( y = 0; y < 8; y++ )
    for( x = 0; x < 256; x++ )
      if( ( pixels[ ( 24 + line * 8 + y ) * ZX81_IOS_WIDTH + 32 + x ] &
            0xff ) < 128 ) count++;
  return count;
}

static void
check( const char *what, int right )
{
  printf( "%s: %s\n", right ? "ok" : "FAILED", what );
  if( !right ) failures++;
}

static void
expect( const char *what, zx81_ios_event wanted )
{
  zx81_ios_event event;

  zx81_ios_wait( 5000 );
  event = zx81_ios_poll_event();
  printf( "%s: %s (%d)\n", event == wanted ? "ok" : "FAILED", what, event );
  if( event != wanted ) failures++;
}

/* Writes the program in the memory as a .p file, like SAVE does. The next
   line is the end of the program: it isn't started when it is loaded. */
static void
save( const char *path )
{
  unsigned int end = memory[16404] | memory[16405] << 8;
  FILE *file = fopen( path, "wb" );

  /* The ROM is in FAST mode meanwhile: it only turns the picture on after
     loading if CDFLAG says that it is off */
  memory[16443] &= 0x7f;
  memory[16425] = memory[16396];
  memory[16426] = memory[16397];
  fwrite( memory + 16393, 1, end - 16393, file );
  fclose( file );
}

/* Plays the sound for a second, as fast as an output would, and returns how
   often it goes up */
static int
listen( void )
{
  static int16_t samples[ 882 * 2 ];
  int second, i, high = 0, count = 0;

  for( second = 0; second < 50; second++ ) {
    frames( 1 );
    zx81_ios_read_sound( samples, 882 );
    for( i = 0; i < 882; i++ ) {
      int now = samples[ 2 * i ] > 1000;
      if( now && !high ) count++;
      high = now;
    }
  }
  return count;
}

int
main( int argc, char **argv )
{
  /* LD HL,table; each pair to the ports 0xdf and 0x0f; 255 is the end */
  static const unsigned char note[] = {
    0x21, 0x92, 0x40, 0x7e, 0xfe, 0xff, 0xc8, 0xd3, 0xdf, 0x23, 0x7e, 0xd3,
    0x0f, 0x23, 0x18, 0xf3, 0, 200, 1, 0, 7, 0x3e, 8, 15, 255
  };
  int cursor, digits, i;
  char bad[ 1024 ];
  FILE *file;

  if( argc < 2 ) return 2;
  folder = argv[1];
  if( zx81_ios_start() ) return 1;
  frames( 150 );
  picture( "start" );
  cursor = black( 23 );
  check( "the K cursor", cursor > 0 && black( 0 ) == 0 );

  /* Ten digits at once: all of them have to arrive */
  type( "1234567890" );
  frames( 20 );
  picture( "digits" );
  digits = black( 23 );
  check( "fast typing", digits > cursor + 100 );

  /* As with two hands: the next key is down before the last one is up */
  zx81_ios_reset();
  frames( 150 );
  for( i = 0; i < 10; i++ ) {
    zx81_ios_key( key_of( "1234567890"[i] ), 1 );
    frames( 3 );
    if( i ) zx81_ios_key( key_of( "1234567890"[ i - 1 ] ), 0 );
    frames( 3 );
  }
  zx81_ios_key( key_of( '0' ), 0 );
  zx81_ios_wait( 5000 );
  frames( 20 );
  picture( "rollover" );
  check( "keys that overlap", black( 23 ) == digits );

  zx81_ios_reset();
  frames( 150 );
  type( "10p^phi^p\n20p2\n" );	/* the second one during the listing */
  frames( 100 );
  picture( "line" );
  check( "two lines of BASIC", black( 0 ) > 0 && black( 1 ) > 0 );
  type( "r\n" );
  frames( 60 );
  picture( "run" );
  check( "RUN", black( 0 ) > 0 && black( 23 ) != cursor );

  expect( "nothing went wrong", ZX81_IOS_EVENT_NONE );

  /* The last byte is needed too: without it the ROM starts again */
  snprintf( bad, sizeof( bad ), "%s/saved.p", folder );
  save( bad );
  zx81_ios_open( bad );
  expect( "a program file", ZX81_IOS_EVENT_NONE );
  frames( 200 );
  type( "r\n" );
  frames( 60 );
  picture( "loaded" );
  check( "RUN after loading", black( 0 ) > 0 );

  /* A note on the ZON X-81: registers and values for its ports, from a
     machine code program in a REM line */
  zx81_ios_reset();
  frames( 150 );
  listen();
  check( "silence", listen() == 0 );
  type( "1eaaaaaaaaaaaaaaaaaaaaaaaaa\n" );
  frames( 40 );
  for( i = 0; i < (int)sizeof( note ); i++ ) {
    char line[ 32 ];
    snprintf( line, sizeof( line ), "o%d^.%d\n", 16514 + i, note[i] );
    type( line );
  }
  type( "t^\nl16514\n" );
  frames( 60 );
  i = listen();
  /* 508 Hz, but this computer may be late, which leaves gaps */
  printf( "a note: %d\n", i );
  check( "a note", i > 400 && i < 520 );
  zx81_ios_reset();
  frames( 50 );
  listen();
  check( "silence after the reset", listen() == 0 );

  zx81_ios_open( "/nonexistent.p" );
  expect( "a missing file", ZX81_IOS_EVENT_UNREADABLE );
  zx81_ios_open( argv[0] );
  expect( "not a program", ZX81_IOS_EVENT_NOT_PROGRAM );
  snprintf( bad, sizeof( bad ), "%s/large.p", folder );
  file = fopen( bad, "wb" );
  for( i = 0; i < 20000; i++ ) fputc( 0, file );
  fclose( file );
  zx81_ios_open( bad );
  expect( "a program for more memory", ZX81_IOS_EVENT_TOO_LARGE );

  for( i = 2; i < argc; i++ ) {
    char name[ 32 ];
    const char *base = strrchr( argv[i], '/' );
    zx81_ios_open( argv[i] );
    expect( base ? base + 1 : argv[i], ZX81_IOS_EVENT_NONE );
    frames( 300 );
    snprintf( name, sizeof( name ), "program%02d", i - 1 );
    picture( name );
  }

  /* While it is paused no frame is run, but the requests are */
  zx81_ios_set_paused( 1 );
  zx81_ios_wait( 1000 );
  usleep( 50000 );
  i = zx81_ios_frames();
  usleep( 200000 );
  check( "pause", (int)zx81_ios_frames() == i );
  zx81_ios_set_paused( 0 );
  frames( 5 );
  zx81_ios_stop();

  printf( "%d failed\n", failures );
  return failures != 0;
}
