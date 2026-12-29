/* KeyboardView.swift: The keyboard of the ZX81 on the screen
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

import SwiftUI
import UIKit
#if canImport(CoreText)
import CoreText
#endif

struct KeyboardView: UIViewRepresentable {
  /* On the 13" iPad in landscape; it isn't higher anywhere */
  static let height: CGFloat = 421
  /* The width divided by the height, as on the machine */
  static let aspect: CGFloat = 2.837

  func makeUIView(context: Context) -> KeyboardUIView { KeyboardUIView() }
  func updateUIView(_ view: KeyboardUIView, context: Context) {}
}

extension UIColor {
  convenience init(rgb: UInt32) {
    self.init(red: CGFloat(rgb >> 16 & 0xff) / 255,
              green: CGFloat(rgb >> 8 & 0xff) / 255,
              blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
  }
}

final class KeyboardUIView: UIView {
  /* area: where a touch is for the key; body: the key itself */
  private struct Place {
    let key: ZX81Key
    let area, body: CGRect
  }
  private var places: [Place] = []

  /* The sizes are for a keyboard this high, with the proportions of the
     machine as measured on a photo: the top of the first row, from row to
     row, and the size of a key */
  private var scale: CGFloat = 1
  private static let height: CGFloat = 462
  private static let keyTop: CGFloat = 5
  private static let rowPitch: CGFloat = 119.75
  private static let keySize = CGSize(width: 96.336, height: 72)

  /* The pressed keys, by their place in the list */
  private var touched: [UITouch: Int] = [:]
  /* How many fingers are on a key */
  private var pressed: [Int32: Int] = [:]

  /* Measured on a photo of the machine */
  static let ground = UIColor(rgb: 0x1f1e24)
  private let face = UIColor(rgb: 0xe9e9ec)
  private let faceDown = UIColor(rgb: 0xb0b0b6)
  private let ink = UIColor(rgb: 0x24222a)
  private let red = UIColor(rgb: 0xe2231f)
  private let label = UIColor(rgb: 0xd3d9dd)
  private let paper = UIColor(rgb: 0xf4f4f6)

  override init(frame: CGRect) {
    super.init(frame: frame)
    isOpaque = true
    backgroundColor = KeyboardUIView.ground
    isMultipleTouchEnabled = true
    contentMode = .redraw
  }

  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    places = []
    guard bounds.width > 0 && bounds.height > 0 else { return }
    scale = bounds.height / KeyboardUIView.height
    let unit = bounds.width / CGFloat(ZX81Key.width)
    let size = CGSize(width: min(KeyboardUIView.keySize.width * scale, unit),
                      height: KeyboardUIView.keySize.height * scale)
    let gap = KeyboardUIView.rowPitch * scale - size.height
    for (row, keys) in ZX81Key.rows.enumerated() {
      let y = (KeyboardUIView.keyTop +
               CGFloat(row) * KeyboardUIView.rowPitch) * scale
      /* The areas of the rows meet half way between the keys, where the texts
         of the two meet */
      let top = row == 0 ? 0 : y - gap / 2
      let bottom = row == ZX81Key.rows.count - 1 ? bounds.height :
        y + size.height + gap / 2
      for (index, key) in keys.enumerated() {
        let x = (CGFloat(ZX81Key.starts[row]) + CGFloat(index)) * unit
        places.append(Place(
          key: key,
          area: CGRect(x: x, y: top, width: unit, height: bottom - top),
          body: CGRect(origin: CGPoint(x: x + (unit - size.width) / 2, y: y),
                       size: size)))
      }
    }
    setNeedsDisplay()
  }

  // MARK: Texts

  private enum Face: String {
    case light = "HelveticaNeue-Light"
    case regular = "HelveticaNeue"
    case medium = "HelveticaNeue-Medium"
  }

  private func font(_ face: Face, _ size: CGFloat) -> UIFont {
    UIFont(name: face.rawValue, size: size * scale) ??
      UIFont.systemFont(ofSize: size * scale)
  }


  /* x: the left edge, the middle or the right edge, as align says; y: the
     base line; space: more of it between the letters, before scaling; room:
     made narrower if it is wider than this */
  private func write(_ text: String, _ x: CGFloat, _ y: CGFloat,
                     _ font: UIFont, _ color: UIColor,
                     align: NSTextAlignment = .center, space: CGFloat = 0,
                     room: CGFloat? = nil) {
    guard !text.isEmpty,
          let context = UIGraphicsGetCurrentContext() else { return }
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: color, .kern: space * scale]
    /* It is after the last letter, too */
    let whole = (text as NSString).size(withAttributes: attributes).width -
      space * scale
    var part: CGFloat = 1
    if let room = room, whole > room { part = room / whole }
    let left = align == .left ? 0 : align == .right ? 1 : CGFloat(0.5)
    context.saveGState()
    context.translateBy(x: x - whole * part * left, y: y - font.ascender)
    context.scaleBy(x: part, y: 1)
    (text as NSString).draw(at: .zero, withAttributes: attributes)
    context.restoreGState()
  }

  /* The letter of the key. x: the middle, y: the base line; height: of the
     capitals; key: the color of the key. The letters of the machine are a
     little thinner than the outlines, so their edge is painted over. */
  private func drawLetters(_ text: String, _ x: CGFloat, _ y: CGFloat,
                           _ height: CGFloat, _ color: UIColor,
                           on key: UIColor) {
    let thinner = height * scale * 0.019
    let path = ZX81Letters.path(text, middle: x, base: y + thinner / 2,
                                height: height * scale + thinner)
    color.setFill()
    path.fill()
    path.lineWidth = thinner
    key.setStroke()
    path.stroke()
  }

  /* That of the system, thin and as high as the capitals beside it */
  private func piFont(as other: UIFont) -> UIFont {
    let size = other.pointSize
    let font = UIFont.systemFont(ofSize: size, weight: .light)
    /* About so in San Francisco, should it not be possible to measure it */
    var high = size * 0.53
    #if canImport(CoreText)
    var character = Array("π".utf16)
    var glyph = [CGGlyph](repeating: 0, count: character.count)
    let measured = font as CTFont
    if CTFontGetGlyphsForCharacters(measured, &character, &glyph,
                                    character.count),
       let path = CTFontCreatePathForGlyph(measured, glyph[0], nil),
       path.boundingBox.maxY > 0 {
      high = path.boundingBox.maxY
    }
    #endif
    return UIFont.systemFont(ofSize: size * other.capHeight / high,
                             weight: .light)
  }

  // MARK: Drawing

  override func draw(_ rect: CGRect) {
    let down = Set(touched.values)
    let labels = font(.regular, 16.8)

    for (index, place) in places.enumerated() {
      let key = place.key, body = place.body
      let color = down.contains(index) ? faceDown : face
      color.setFill()
      UIBezierPath(roundedRect: body, cornerRadius: 7 * scale).fill()

      let left = body.minX + 8.5 * scale
      write(key.above, left, body.minY - 4.5 * scale, labels, label,
            align: .left, space: 1.1)
      write(key.below, left, body.maxY + 17.2 * scale,
            key.below == "π" ? piFont(as: labels) : labels, label,
            align: .left, space: 1.1)

      let middle = body.midX, top = body.minY
      switch key.code {
      case ZX81Key.shift:
        /* Lower where the keys are narrow */
        drawLetters(key.main, middle, top + 48 * scale,
                    min(24.3, body.width / scale * 0.262), red, on: color)
        continue
      case ZX81Key.newLine:
        let thin = font(.light, 20.5)
        write("NEW", middle, top + 42 * scale, thin, ink)
        write("LINE", middle, top + 63.5 * scale, thin, ink)
      case ZX81Key.space:
        write(key.main, middle, top + 57 * scale, font(.light, 20.5), ink)
      default:
        if key.main == "." {
          bar(body.minX + body.width * 0.31, top + 46 * scale, 6, 6, ink)
        } else {
          let x = body.minX + body.width * 0.262
          drawLetters(key.main, x, body.maxY - 9 * scale, 33.3, ink,
                      on: color)
          if key.main == "0" {
            line([(x - 6.5 * scale, body.maxY - 7 * scale),
                  (x + 6.5 * scale, body.maxY - 43 * scale)], ink, 2.2)
          }
        }
      }
      drawRed(key.red, in: body)
      if !key.graphic.isEmpty { drawGraphic(key.graphic, in: body) }
    }
  }

  /* x, y: its middle; the size is before scaling */
  private func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat,
                   _ height: CGFloat, _ color: UIColor) {
    color.setFill()
    UIRectFill(CGRect(x: x - width * scale / 2, y: y - height * scale / 2,
                      width: width * scale, height: height * scale))
  }

  private func line(_ points: [(CGFloat, CGFloat)], _ color: UIColor,
                    _ width: CGFloat, closed: Bool = false) {
    let path = UIBezierPath()
    for (index, point) in points.enumerated() {
      let place = CGPoint(x: point.0, y: point.1)
      if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
    }
    if closed { path.close() }
    path.lineWidth = width * scale
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    color.setStroke()
    path.stroke()
  }

  /* What the key gives with SHIFT */
  private func drawRed(_ text: String, in body: CGRect) {
    let top = body.minY, s = scale
    let right = body.minX + body.width * 0.875
    let x = body.minX + body.width * 0.735	// the middle of the signs
    let thin: CGFloat = 2.1

    switch text {
    case "":
      break
    case "GRAPHICS", "FUNCTION", "RUBOUT":
      write(text, body.midX, top + 17 * s, font(.medium, 17), red,
            space: 0.6, room: body.width * 0.8)
    case "⇦", "⇨", "⇧", "⇩":
      drawArrow(text, in: CGRect(x: right - 46 * s, y: top + 4.5 * s,
                                 width: 45 * s, height: 23 * s))
    case "*":
      drawStar(x, top + 14 * s)
    case "**":
      drawStar(x - 7 * s, top + 14 * s)
      drawStar(x + 7 * s, top + 14 * s)
    case "-":
      bar(x, top + 14 * s, 13, 3.2, red)
    case "+":
      line([(x - 7.5 * s, top + 14 * s), (x + 7.5 * s, top + 14 * s)], red,
           thin)
      line([(x, top + 6.5 * s), (x, top + 21.5 * s)], red, thin)
    case "=", "<", ">", "<=", ">=", "<>":
      var edge = x + (text.count > 1 ? 18 : 8) * s
      for sign in text.reversed() {
        if sign == "=" {
          for y in [10, 18] as [CGFloat] {
            line([(edge - 15 * s, top + y * s), (edge, top + y * s)], red,
                 thin)
          }
        } else {
          let point = sign == "<" ? edge - 16 * s : edge
          let open = sign == "<" ? edge : edge - 16 * s
          line([(open, top + 7 * s), (point, top + 14 * s),
                (open, top + 21 * s)], red, thin)
        }
        edge -= 20 * s
      }
    case "/":
      line([(x - 3.5 * s, top + 28 * s), (x + 3.5 * s, top + 6 * s)], red,
           thin)
    case "\"":
      drawQuote(x + 6.5 * s, top)
    case "\"\"":
      drawQuote(x - 12 * s, top)
      drawQuote(x + 9 * s, top)
    case ":":
      bar(x, top + 9.2 * s, 3.4, 3.4, red)
      bar(x, top + 24.7 * s, 3.4, 3.4, red)
    case ";":
      bar(x, top + 7.5 * s, 3.4, 3.4, red)
      write(",", x, top + 22.5 * s, font(.regular, 27), red)
    case ",":
      write(text, x, top + 15 * s, font(.regular, 27), red)
    case "£":
      write(text, x + 3.3 * s, top + 25 * s, font(.medium, 27), red)
    case "$", "(", ")", "?":
      write(text, x, top + 25.5 * s, font(.regular, 27), red)
    default:				// a word
      write(text, right + 1.3 * s, top + 17 * s, font(.medium, 17), red,
            align: .right, space: 0.6, room: body.width * 0.8)
    }
  }

  private func drawQuote(_ x: CGFloat, _ top: CGFloat) {
    red.setFill()
    for side in [-3.2, 3.2] as [CGFloat] {
      let path = UIBezierPath()
      let middle = x + side * scale, y = top + 6.5 * scale
      path.move(to: CGPoint(x: middle - 2 * scale, y: y))
      path.addLine(to: CGPoint(x: middle + 2 * scale, y: y))
      path.addLine(to: CGPoint(x: middle + scale, y: y + 9.5 * scale))
      path.addLine(to: CGPoint(x: middle - scale, y: y + 9.5 * scale))
      path.close()
      path.fill()
    }
  }

  private func drawStar(_ x: CGFloat, _ y: CGFloat) {
    for ray in 0..<5 {
      let angle = CGFloat.pi / 2 + CGFloat(ray) * CGFloat.pi * 0.4
      line([(x, y), (x + 4.5 * scale * cos(angle),
                     y - 4.5 * scale * sin(angle))], red, 1.8)
    }
  }

  private func drawArrow(_ arrow: String, in box: CGRect) {
    /* How far along the arrow, from the point, and how far across it */
    let outline: [(CGFloat, CGFloat)] = [
      (0, 0.5), (0.45, 0), (0.45, 0.27), (1, 0.27), (1, 0.73), (0.45, 0.73),
      (0.45, 1),
    ]
    let points: [(CGFloat, CGFloat)] = outline.map { along, across in
      let x: CGFloat, y: CGFloat
      switch arrow {
      case "⇦": (x, y) = (along, across)
      case "⇨": (x, y) = (1 - along, across)
      case "⇧": (x, y) = (across, along)
      default: (x, y) = (across, 1 - along)
      }
      return (box.minX + x * box.width, box.minY + y * box.height)
    }
    line(points, red, 1.7, closed: true)
  }

  private func drawGraphic(_ quarters: [Int], in body: CGRect) {
    /* On whole points, or a line can be seen between the quarters */
    let half = (13.5 * scale).rounded()
    let box = CGRect(
      x: (body.minX + body.width * 0.865).rounded() - 2 * half,
      y: (body.maxY - 10 * scale).rounded() - 2 * half,
      width: 2 * half, height: 2 * half)
    paper.setFill()
    UIRectFill(box)
    ink.setFill()
    for (index, value) in quarters.enumerated() where value > 0 {
      let quarter = CGRect(x: box.minX + CGFloat(index % 2) * half,
                           y: box.minY + CGFloat(index / 2) * half,
                           width: half, height: half)
      if value == 1 {
        UIRectFill(quarter)
        continue
      }
      let dot = half / 6
      for place in 0..<36 where (place % 6 + place / 6) % 2 == 0 {
        UIRectFill(CGRect(x: quarter.minX + CGFloat(place % 6) * dot,
                          y: quarter.minY + CGFloat(place / 6) * dot,
                          width: dot, height: dot))
      }
    }
    let frame = UIBezierPath(rect: box)
    frame.lineWidth = 1.3 * scale
    ink.setStroke()
    frame.stroke()
  }

  // MARK: Touches

  private func press(_ code: Int32) {
    pressed[code, default: 0] += 1
    if pressed[code] == 1 { zx81_ios_key(code, 1) }
  }

  private func release(_ code: Int32) {
    guard let count = pressed[code] else { return }
    pressed[code] = count > 1 ? count - 1 : nil
    if count == 1 { zx81_ios_key(code, 0) }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    for touch in touches {
      let point = touch.location(in: self)
      guard let index = places.firstIndex(where: {
        $0.area.contains(point)
      }) else { continue }
      touched[touch] = index
      press(places[index].key.code)
    }
    setNeedsDisplay()
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for touch in touches {
      if let index = touched.removeValue(forKey: touch) {
        release(places[index].key.code)
      }
    }
    setNeedsDisplay()
  }

  override func touchesCancelled(_ touches: Set<UITouch>,
                                 with event: UIEvent?) {
    touchesEnded(touches, with: event)
  }

  override func willMove(toWindow window: UIWindow?) {
    super.willMove(toWindow: window)
    if window == nil { touchesEnded(Set(touched.keys), with: nil) }
  }
}
