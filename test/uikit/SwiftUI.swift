/* SwiftUI.swift: What KeyboardView.swift needs of SwiftUI, for Linux */
import UIKit

public struct UIViewRepresentableContext {}
public protocol UIViewRepresentable {
  associatedtype UIViewType
  typealias Context = UIViewRepresentableContext
  func makeUIView(context: Context) -> UIViewType
  func updateUIView(_ view: UIViewType, context: Context)
}
