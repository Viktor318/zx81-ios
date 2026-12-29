/* ScreenView.swift: The picture of the ZX81, and a real keyboard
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

struct ScreenView: UIViewRepresentable {
  @EnvironmentObject var emulator: Emulator

  func makeUIView(context: Context) -> ScreenUIView {
    let view = ScreenUIView()
    emulator.screen = view
    return view
  }

  func updateUIView(_ view: ScreenUIView, context: Context) {}
}

final class ScreenUIView: UIView {
  private let picture = CALayer()
  /* What each held key of the real keyboard was sent as */
  private var held: [UIKeyboardHIDUsage: [Int32]] = [:]

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .black
    picture.contentsGravity = .resize
    picture.magnificationFilter = .nearest
    picture.actions = ["contents": NSNull(), "bounds": NSNull(),
                       "position": NSNull()]
    layer.addSublayer(picture)
  }

  required init?(coder: NSCoder) { fatalError() }

  /* Each pixel of the ZX81 is the same whole number of pixels here */
  override func layoutSubviews() {
    super.layoutSubviews()
    let screen = window?.screen.scale ?? traitCollection.displayScale
    var height = min(bounds.width * 3 / 4, bounds.height)
    if screen > 0 {
      let lines = CGFloat(ZX81_IOS_HEIGHT)
      let times = (height * screen / lines + 0.001).rounded(.down)
      /* Too small for even one: it has to be reduced */
      if times >= 1 { height = times * lines / screen }
    }
    let width = height * 4 / 3

    /* On whole pixels of the iPad, wherever this view is in the window */
    let place = convert(CGPoint.zero, to: nil)
    func whole(_ middle: CGFloat, _ size: CGFloat, _ start: CGFloat)
      -> CGFloat {
      guard screen > 0 else { return middle - size / 2 }
      return ((middle - size / 2 + start) * screen).rounded() / screen - start
    }
    picture.frame = CGRect(x: whole(bounds.midX, width, place.x),
                           y: whole(bounds.midY, height, place.y),
                           width: width, height: height)
  }

  func show(_ pixels: [UInt32], width: Int, height: Int) {
    let data = pixels.withUnsafeBytes {
      Data(bytes: $0.baseAddress!, count: width * height * 4)
    }
    guard let provider = CGDataProvider(data: data as CFData) else { return }
    picture.contents = CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGBitmapInfo(rawValue:
        CGImageAlphaInfo.noneSkipFirst.rawValue |
        CGBitmapInfo.byteOrder32Little.rawValue),
      provider: provider, decode: nil, shouldInterpolate: false,
      intent: .defaultIntent)
  }

  // MARK: Real keyboard

  override var canBecomeFirstResponder: Bool { true }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil { becomeFirstResponder() }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    /* A dialog may have taken the keyboard away */
    becomeFirstResponder()
  }

  /* The keys of the ZX81 for those that aren't characters: with SHIFT the
     arrows, RUBOUT, FUNCTION (Tab) and EDIT (Esc) */
  private static let special: [UIKeyboardHIDUsage: [Int32]] = {
    func code(_ key: Character) -> Int32 { ZX81Key.code(of: key)! }
    let shift = ZX81Key.shift
    return [
      .keyboardReturnOrEnter: [ZX81Key.newLine],
      .keypadEnter: [ZX81Key.newLine],
      .keyboardSpacebar: [ZX81Key.space],
      .keyboardLeftShift: [shift], .keyboardRightShift: [shift],
      .keyboardDeleteOrBackspace: [shift, code("0")],
      .keyboardLeftArrow: [shift, code("5")],
      .keyboardDownArrow: [shift, code("6")],
      .keyboardUpArrow: [shift, code("7")],
      .keyboardRightArrow: [shift, code("8")],
      .keyboardTab: [shift, ZX81Key.newLine],
      .keyboardEscape: [shift, code("1")],
    ]
  }()

  /* The keys of the ZX81 for what was pressed. The layout of the keyboard
     (Hungarian, English...) decides the character. */
  private func codes(for key: UIKey) -> [Int32]? {
    if let codes = ScreenUIView.special[key.keyCode] { return codes }
    if let character = key.characters.first {
      if let base = ZX81Key.shifted[character],
         let code = ZX81Key.code(of: base) {
        return [ZX81Key.shift, code]
      }
      if character == ".", let code = ZX81Key.code(of: ".") { return [code] }
    }
    guard let plain = key.charactersIgnoringModifiers.uppercased().first,
          plain.isASCII, plain.isLetter || plain.isNumber,
          let code = ZX81Key.code(of: plain) else { return nil }
    return [code]
  }

  override func pressesBegan(_ presses: Set<UIPress>,
                             with event: UIPressesEvent?) {
    var others = Set<UIPress>()
    for press in presses {
      guard let key = press.key, !key.modifierFlags.contains(.command),
            let sent = codes(for: key) else {
        others.insert(press)
        continue
      }
      if held[key.keyCode] != nil { continue }
      for code in sent { zx81_ios_key(code, 1) }
      held[key.keyCode] = sent
    }
    if !others.isEmpty { super.pressesBegan(others, with: event) }
  }

  override func pressesEnded(_ presses: Set<UIPress>,
                             with event: UIPressesEvent?) {
    var others = Set<UIPress>()
    for press in presses {
      guard let key = press.key,
            let sent = held.removeValue(forKey: key.keyCode) else {
        others.insert(press)
        continue
      }
      for code in sent.reversed() {
        /* Another key may still need the SHIFT */
        if !held.values.contains(where: { $0.contains(code) }) {
          zx81_ios_key(code, 0)
        }
      }
    }
    if !others.isEmpty { super.pressesEnded(others, with: event) }
  }

  override func pressesCancelled(_ presses: Set<UIPress>,
                                 with event: UIPressesEvent?) {
    pressesEnded(presses, with: event)
  }

  override func resignFirstResponder() -> Bool {
    if !held.isEmpty {
      held = [:]
      zx81_ios_release_all()
    }
    return super.resignFirstResponder()
  }
}
