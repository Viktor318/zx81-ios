# sources.sh: The files of the core and how to compile them, for build-core.sh
# and test/test.sh
CORE_C="81/zx81config.c 81/sound/sound.c 81/sp0256.c 81/peripherals/dev8255.c
  81/Ace/ace.c 81/zx81/zx81.c 81/zx81/rompatch.c 81/zx81/snap.c 81/z80/z80.c
  81/z80/z80_ops.c src/coreopt.c src/keybovl.c src/eo.c src/version.c
  src/kbds/zx81kbd.c src/gamedb/sha1.c"
CORE_CXX="81/kbstatus.cpp 81/ide/ide.cpp 81/Utils.cpp 81/tzx/TZXFILE.cpp
  81/tzx/tzxadd.cpp 81/tzx/tzxload.cpp 81/tzx/tzxevent.cpp
  81/tzx/tzxEventGeneral.cpp 81/tzx/tzxEventTurbo.cpp
  81/tzx/tzxEventMisc.cpp src/libretro.cpp src/compat.cpp"
CORE_INCLUDES=""
for folder in . src 81/Ace 81/ide 81/peripherals 81/sound 81/wavtape 81/zx81 \
              81/z80 81/zxprinter 81/tzx 81; do
  CORE_INCLUDES="$CORE_INCLUDES -I$ROOT/core/$folder"
done
# The core is old code: what newer compilers refuse is only a warning here,
# and those are not shown
# sha1.c has a main() of its own, for its test
CORE_FLAGS="-w -fno-strict-aliasing -fcommon -Dmain=core_main"

# compile_core <folder of the object files>, with CC, CXX and CFLAGS
compile_core() {
  local file
  for file in $CORE_C; do
    $CC $CFLAGS -std=gnu11 $CORE_FLAGS $CORE_INCLUDES \
      -c "$ROOT/core/$file" -o "$1/$(basename "$file" .c).o" || return 1
  done
  for file in $CORE_CXX; do
    $CXX $CFLAGS -std=gnu++11 $CORE_FLAGS $CORE_INCLUDES \
      -c "$ROOT/core/$file" -o "$1/$(basename "$file" .cpp)_cxx.o" || return 1
  done
  $CC $CFLAGS -std=gnu11 -Wall -Wextra -I"$ROOT/core/src" \
    -I"$ROOT/core/81/z80" -I"$ROOT/engine" \
    -c "$ROOT/engine/zx81_ios.c" -o "$1/zx81_ios.o"
}
