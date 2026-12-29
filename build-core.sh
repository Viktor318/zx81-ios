#!/bin/bash
# build-core.sh: Builds the core and the engine for iOS (on macOS, with Xcode)
#   ./build-core.sh iphoneos          for the iPad and the iPhone
#   ./build-core.sh iphonesimulator   for the simulator, on this kind of Mac
# The result is build/<sdk>/libzx81core.a.

set -euo pipefail

SDK="${1:?iphoneos or iphonesimulator}"
MIN_IOS="${MIN_IOS:-17.4}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/build/$SDK"

case "$SDK" in
  iphoneos) TARGET="arm64-apple-ios$MIN_IOS" ;;
  iphonesimulator) TARGET="$(uname -m)-apple-ios$MIN_IOS-simulator" ;;
  *) echo "Unknown SDK: $SDK" >&2; exit 1 ;;
esac

rm -rf "$OUT"
mkdir -p "$OUT/objects"

# For the About window, see project.yml
cat > "$ROOT/build/version.xcconfig" <<END
ZX81_BUILD_DATE = $(date +%Y-%m-%d)
ZX81_COMMIT = $(git -C "$ROOT" rev-parse --short=8 HEAD 2>/dev/null || echo "?")
END
cat "$ROOT/build/version.xcconfig"

SYSROOT="$(xcrun --sdk "$SDK" --show-sdk-path)"
CC="$(xcrun --sdk "$SDK" --find clang)"
CXX="$(xcrun --sdk "$SDK" --find clang++)"
CFLAGS="-target $TARGET -isysroot $SYSROOT -O2 -g"
. "$ROOT/sources.sh"
compile_core "$OUT/objects"

xcrun libtool -static -o "$OUT/libzx81core.a" "$OUT"/objects/*.o
ls -l "$OUT/libzx81core.a"
