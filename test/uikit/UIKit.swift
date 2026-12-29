/* UIKit.swift: As much of UIKit as the keyboard needs, for Linux: what is
   drawn goes into an SVG picture. The fonts are TeX Gyre Heros, which is
   close to the Helvetica Neue of the iPad. See keyboard.sh. */

@_exported import Foundation

public final class UIColor {
  let red, green, blue, alpha: CGFloat
  public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
    self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
  }
  var text: String {
    String(format: "rgb(%d,%d,%d)", Int((red * 255).rounded()),
           Int((green * 255).rounded()), Int((blue * 255).rounded()))
  }
  nonisolated(unsafe) static var fill = "black"
  nonisolated(unsafe) static var stroke = "black"
  public func setFill() { UIColor.fill = text }
  public func setStroke() { UIColor.stroke = text }
}

public final class CGContext {
  public nonisolated(unsafe) static var svg = ""
  nonisolated(unsafe) static let current = CGContext()
  private var saved: [String] = []
  private var state = ""
  func add(_ element: String) {
    CGContext.svg += state.isEmpty ? element + "\n"
                                   : "<g transform=\"\(state)\">\(element)</g>\n"
  }
  public func saveGState() { saved.append(state) }
  public func restoreGState() { state = saved.removeLast() }
  public func translateBy(x: CGFloat, y: CGFloat) {
    state += "translate(\(x) \(y)) "
  }
  public func scaleBy(x: CGFloat, y: CGFloat) { state += "scale(\(x) \(y)) " }
}
public func UIGraphicsGetCurrentContext() -> CGContext? { .current }
public func UIRectFill(_ r: CGRect) {
  CGContext.current.add("<rect x=\"\(r.minX)\" y=\"\(r.minY)\" width=\"\(r.width)\" height=\"\(r.height)\" fill=\"\(UIColor.fill)\"/>")
}

public enum CGLineCap { case butt, round }
public enum CGLineJoin { case miter, round }
public final class UIBezierPath {
  private var path = ""
  public var lineWidth: CGFloat = 1
  public var lineCapStyle = CGLineCap.butt
  public var lineJoinStyle = CGLineJoin.miter
  public init() {}
  public init(rect r: CGRect) {
    path = "M\(r.minX) \(r.minY)H\(r.maxX)V\(r.maxY)H\(r.minX)Z"
  }
  public init(roundedRect r: CGRect, cornerRadius c: CGFloat) {
    path = "M\(r.minX + c) \(r.minY)H\(r.maxX - c)a\(c) \(c) 0 0 1 \(c) \(c)" +
      "V\(r.maxY - c)a\(c) \(c) 0 0 1 \(-c) \(c)H\(r.minX + c)" +
      "a\(c) \(c) 0 0 1 \(-c) \(-c)V\(r.minY + c)a\(c) \(c) 0 0 1 \(c) \(-c)Z"
  }
  public func move(to p: CGPoint) { path += "M\(p.x) \(p.y)" }
  public func addLine(to p: CGPoint) { path += "L\(p.x) \(p.y)" }
  public func addCurve(to p: CGPoint, controlPoint1 a: CGPoint,
                       controlPoint2 b: CGPoint) {
    path += "C\(a.x) \(a.y) \(b.x) \(b.y) \(p.x) \(p.y)"
  }
  public func close() { path += "Z" }
  public func fill() {
    CGContext.current.add("<path d=\"\(path)\" fill=\"\(UIColor.fill)\"/>")
  }
  public func stroke() {
    CGContext.current.add("<path d=\"\(path)\" fill=\"none\" stroke=\"\(UIColor.stroke)\" stroke-width=\"\(lineWidth)\" stroke-linecap=\"\(lineCapStyle)\" stroke-linejoin=\"\(lineJoinStyle)\"/>")
  }
}

public final class UIFont {
  public struct Weight { public static let light = Weight() }
  let name: String
  public let pointSize: CGFloat
  public var ascender: CGFloat { pointSize * 0.95 }
  public var capHeight: CGFloat { pointSize * 0.72 }
  public init?(name: String, size: CGFloat) {
    guard fontWidths[name] != nil else { return nil }
    self.name = name
    pointSize = size
  }
  public static func systemFont(ofSize size: CGFloat,
                                weight: Weight = .light) -> UIFont {
    UIFont(name: "HelveticaNeue", size: size)!
  }
  var css: String {
    switch name {
    case "HelveticaNeue-Medium":
      return "font-family=\"TeX Gyre Heros\" stroke-width=\"\(pointSize * 0.02)\""
    default: return "font-family=\"TeX Gyre Heros\""
    }
  }
  func width(_ text: String) -> CGFloat {
    let table = fontWidths[name]!
    return text.reduce(0) { $0 + CGFloat(table[$1] ?? 600) } * pointSize / 1000
  }
}

public enum NSTextAlignment { case left, center, right }
extension NSAttributedString.Key {
  public static let font = NSAttributedString.Key("font")
  public static let foregroundColor = NSAttributedString.Key("color")
  public static let kern = NSAttributedString.Key("kern")
}
extension NSString {
  private func space(_ a: [NSAttributedString.Key: Any]) -> CGFloat {
    (a[.kern] as? CGFloat ?? 0) * CGFloat(description.count)
  }
  public func size(withAttributes a: [NSAttributedString.Key: Any]) -> CGSize {
    let font = a[.font] as! UIFont
    return CGSize(width: font.width(description) + space(a), height: font.pointSize * 1.2)
  }
  public func draw(at p: CGPoint,
                   withAttributes a: [NSAttributedString.Key: Any]) {
    let font = a[.font] as! UIFont, color = (a[.foregroundColor] as! UIColor).text
    let text = description.replacingOccurrences(of: "&", with: "&amp;")
      .replacingOccurrences(of: "<", with: "&lt;")
    let stroke = font.name.hasSuffix("Medium") ? " stroke=\"\(color)\"" : ""
    CGContext.current.add("<text x=\"\(p.x)\" y=\"\(p.y + font.ascender)\" font-size=\"\(font.pointSize)\" letter-spacing=\"\(a[.kern] as? CGFloat ?? 0)\" fill=\"\(color)\"\(stroke) \(font.css)>\(text)</text>")
  }
}

open class UIEvent {}
open class UIWindow {}
public final class UITouch: Hashable {
  public var point: CGPoint
  public init(_ point: CGPoint) { self.point = point }
  public func location(in view: UIView?) -> CGPoint { point }
  public static func == (a: UITouch, b: UITouch) -> Bool { a === b }
  public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}
open class UIView {
  public enum ContentMode { case redraw }
  public var frame: CGRect
  public var bounds: CGRect {
    CGRect(x: 0, y: 0, width: frame.width, height: frame.height)
  }
  public var isOpaque = false, isMultipleTouchEnabled = false
  public var backgroundColor: UIColor?
  public var contentMode = ContentMode.redraw
  public init(frame: CGRect) { self.frame = frame }
  public convenience init() { self.init(frame: .zero) }
  public required init?(coder: NSCoder) { nil }
  open func layoutSubviews() {}
  open func draw(_ rect: CGRect) {}
  public func setNeedsDisplay() {}
  public func setNeedsLayout() {}
  open func willMove(toWindow window: UIWindow?) {}
  open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
  open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
  open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}
}
