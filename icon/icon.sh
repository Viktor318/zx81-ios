#!/bin/bash
# icon.sh: Makes the pictures of the icon from icon.svg; needs rsvg-convert
# and Pillow (the icon of an application can't be transparent)
set -euo pipefail
cd "$(dirname "$0")"
OUT=../App/Assets.xcassets
rsvg-convert -w 1024 -h 1024 icon.svg -o $OUT/AppIcon.appiconset/icon.png
rsvg-convert -w 216 -h 216 icon.svg -o $OUT/Logo.imageset/logo.png
python3 - $OUT/AppIcon.appiconset/icon.png $OUT/Logo.imageset/logo.png <<'P'
import sys
from PIL import Image
for file in sys.argv[1:]:
    Image.open(file).convert('RGB').save(file, optimize=True)
P
