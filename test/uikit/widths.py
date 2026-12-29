#!/usr/bin/env python3
"""widths.py: the widths of the letters of TeX Gyre Heros, for UIKit.swift"""
from fontTools.ttLib import TTFont
FOLDER = '/usr/share/texmf/fonts/opentype/public/tex-gyre/'
print('let fontWidths: [String: [Character: Int]] = [')
for name, file in (('HelveticaNeue-CondensedBold', 'texgyreheroscn-bold'),
                   ('HelveticaNeue-Light', 'texgyreheros-regular'),
                   ('HelveticaNeue', 'texgyreheros-regular'),
                   ('HelveticaNeue-Medium', 'texgyreheros-regular')):
    f = TTFont(FOLDER + file + '.otf')
    cmap = f.getBestCmap()
    print('  "%s": [' % name + ', '.join('"%s": %d' % (
        chr(c).replace('\\', '\\\\').replace('"', '\\"'), f['hmtx'][cmap[c]][0])
        for c in list(range(32, 127)) + [0xa3, 0x3c0] if c in cmap) + '],')
print(']')
