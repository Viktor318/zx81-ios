/* ZX81Key.swift: The keys of the ZX81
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

/* code: for zx81_ios_key(); the rest is what is written on the key and above
   and below it */
struct ZX81Key {
  let code: Int32
  let main: String
  var red = "", above = "", below = ""
  /* The quarters of the graphic character: top left, top right, bottom left,
     bottom right; 0 paper, 1 ink, 2 grey. Empty if there is none. */
  var graphic: [Int] = []

  static let shift: Int32 = 0
  static let newLine: Int32 = 48
  static let space: Int32 = 56

  /* The half rows of the keyboard as the machine reads them, each from the
     edge to the middle; ^ is SHIFT, > NEW LINE, _ SPACE */
  private static let matrix = ["^ZXCV", "ASDFG", "QWERT", "12345", "09876",
                               "POIUY", ">LKJH", "_.MNB"]

  static func code(of character: Character) -> Int32? {
    for (row, keys) in matrix.enumerated() {
      if let place = keys.firstIndex(of: character) {
        return Int32(row * 8 + keys.distance(from: keys.startIndex, to: place))
      }
    }
    return nil
  }

  private static func keys(_ rows: String) -> [ZX81Key] {
    rows.split(separator: "\n").map { line in
      let part = line.split(separator: "~", omittingEmptySubsequences: false)
        .map(String.init)
      let code: Int32
      switch part[0] {
      case "SHIFT": code = shift
      case "NEW LINE": code = newLine
      case "SPACE": code = space
      default: code = self.code(of: Character(part[0]))!
      }
      return ZX81Key(code: code, main: part[0], red: part[1], above: part[2],
                     below: part[3],
                     graphic: part[4].compactMap { $0.wholeNumberValue })
    }
  }

  static let rows: [[ZX81Key]] = [
    keys("""
      1~EDIT~~~1000
      2~AND~~~0100
      3~THEN~~~0001
      4~TO~~~0010
      5~⇦~~~1010
      6~⇩~~~0011
      7~⇧~~~1100
      8~⇨~~~0101
      9~GRAPHICS~~~
      0~RUBOUT~~~
      """),
    keys("""
      Q~""~PLOT~SIN~0111
      W~OR~UNPLOT~COS~1011
      E~STEP~REM~TAN~1110
      R~<=~RUN~INT~1101
      T~<>~RAND~RND~0110
      Y~>=~RETURN~STR$~1001
      U~$~IF~CHR$~
      I~(~INPUT~CODE~
      O~)~POKE~PEEK~
      P~"~PRINT~TAB~
      """),
    keys("""
      A~STOP~NEW~ARCSIN~2222
      S~LPRINT~SAVE~ARCCOS~2200
      D~SLOW~DIM~ARCTAN~0022
      F~FAST~FOR~SGN~2211
      G~LLIST~GOTO~ABS~1122
      H~**~GOSUB~SQR~2222
      J~-~LOAD~VAL~
      K~+~LIST~LEN~
      L~=~LET~USR~
      NEW LINE~FUNCTION~~~
      """),
    keys("""
      SHIFT~~~~
      Z~:~COPY~LN~
      X~;~CLEAR~EXP~
      C~?~CONT~AT~
      V~/~CLS~~
      B~*~SCROLL~IN KEY$~
      N~<~NEXT~NOT~
      M~>~PAUSE~π~
      .~,~~~
      SPACE~£~BREAK~~
      """),
  ]

  /* How many keys to the right each row begins, as on the machine */
  static let starts: [Double] = [0, 0.539, 0.769, 0.284]
  /* So many keys are the width of the keyboard */
  static let width = 10.769

  /* The characters of a real keyboard that need SHIFT on the ZX81, by the
     key they are on */
  static let shifted: [Character: Character] = [
    "$": "U", "(": "I", ")": "O", "\"": "P", "-": "J", "+": "K", "=": "L",
    ":": "Z", ";": "X", "?": "C", "/": "V", "*": "B", "<": "N", ">": "M",
    ",": ".", "£": "_",
  ]
}
