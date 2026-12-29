#!/bin/bash
# keyboard.sh: Compiles the real keyboard code on Linux, draws it and types on
# it. Needs swiftc (SWIFTC), rsvg-convert, fontTools and TeX Gyre Heros; run
# test/test.sh with the same folder before it, for the engine.
#   test/uikit/keyboard.sh <folder>
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$HERE/../.."
OUT="${1:?a folder}"
SWIFTC="${SWIFTC:-swiftc}"
mkdir -p "$OUT/swift"
cd "$OUT/swift"
rm -f lib*.a	# they would only be added to
python3 "$HERE/widths.py" > widths.swift
"$SWIFTC" -parse-as-library -emit-module -emit-library -static -module-name UIKit "$HERE/UIKit.swift" widths.swift
"$SWIFTC" -parse-as-library -emit-module -emit-library -static -module-name SwiftUI -I. "$HERE/SwiftUI.swift"
"$SWIFTC" -I. -L. -import-objc-header "$ROOT/engine/zx81_ios.h" -o keyboard \
  "$HERE/main.swift" "$ROOT/App/KeyboardView.swift" "$ROOT/App/ZX81Key.swift" \
  "$ROOT/App/ZX81Letters.swift" \
  -lUIKit -lSwiftUI $(ls "$OUT"/objects/*.o | grep -v /test.o) -lstdc++
./keyboard "$OUT"
for file in portrait landscape small; do
  rsvg-convert -z 2 "$OUT/$file.svg" -o "$OUT/$file.png"
done
