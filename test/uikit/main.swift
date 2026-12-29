/* main.swift: Draws the keyboard into a picture and types on it */
import UIKit

func picture(_ file: String, _ width: CGFloat, _ height: CGFloat,
             _ touches: [CGPoint] = []) {
  let view = KeyboardUIView(
    frame: CGRect(x: 0, y: 0, width: width, height: height))
  view.layoutSubviews()
  let down = Set(touches.map { UITouch($0) })
  view.touchesBegan(down, with: nil)
  CGContext.svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\"><rect width=\"100%\" height=\"100%\" fill=\"#1f1e24\"/>\n"
  view.draw(view.bounds)
  view.touchesEnded(down, with: nil)
  try! (CGContext.svg + "</svg>").write(toFile: file, atomically: true,
                                        encoding: .utf8)
}

func frames(_ count: UInt32) {
  let from = zx81_ios_frames()
  while zx81_ios_frames() &- from < count { usleep(2000) }
}

let folder = CommandLine.arguments[1]
picture(folder + "/portrait.svg", 1024, 361)
picture(folder + "/landscape.svg", 1194, 421, [CGPoint(x: 80, y: 360)])
picture(folder + "/small.svg", 744, 262)

/* 10 PRINT "HI", with fingers on the middles of the keys */
_ = zx81_ios_start()
frames(150)
let view = KeyboardUIView(frame: CGRect(x: 0, y: 0, width: 1024, height: 361))
view.layoutSubviews()
func middle(_ name: String) -> CGPoint {
  for (row, keys) in ZX81Key.rows.enumerated() {
    if let index = keys.firstIndex(where: { $0.main == name }) {
      return CGPoint(
        x: (ZX81Key.starts[row] + Double(index) + 0.5) * 1024 / ZX81Key.width,
        y: (41 + Double(row) * 119.75) * 361 / 462)
    }
  }
  fatalError(name)
}
for name in ["1", "0", "P", "^P", "H", "I", "^P", "NEW LINE"] {
  let shift: Set = [UITouch(middle("SHIFT"))]
  let key: Set = [UITouch(middle(name.replacingOccurrences(of: "^", with: "")))]
  if name.hasPrefix("^") { view.touchesBegan(shift, with: nil) }
  view.touchesBegan(key, with: nil)
  view.touchesEnded(key, with: nil)
  if name.hasPrefix("^") { view.touchesEnded(shift, with: nil) }
}
_ = zx81_ios_wait(10000)
frames(100)
var pixels = [UInt32](repeating: 0, count: 320 * 240), serial: UInt32 = 0
_ = zx81_ios_copy_frame(&pixels, &serial)
var file = Data("P5 320 240 255\n".utf8)
file.append(contentsOf: pixels.map { UInt8($0 & 255) })
try! file.write(to: URL(fileURLWithPath: folder + "/typed.pgm"))
zx81_ios_stop()
