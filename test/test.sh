#!/bin/bash
# test.sh: Tries the engine on this computer, without the iPad
#   test/test.sh <folder for the pictures> [program.p ...]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:?a folder for the pictures}"
shift
mkdir -p "$OUT/objects"
CC="${CC:-cc}"; CXX="${CXX:-c++}"; CFLAGS="${CFLAGS:--O2 -g}"
. "$ROOT/sources.sh"
compile_core "$OUT/objects"
$CC $CFLAGS -Wall -Wextra -I"$ROOT/engine" -c "$ROOT/test/engine.c" -o "$OUT/objects/test.o"
$CXX $CFLAGS "$OUT"/objects/*.o -o "$OUT/engine" -lpthread
"$OUT/engine" "$OUT" "$@"
