/* ContentView.swift: The window of the application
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
import UniformTypeIdentifiers

struct ContentView: View {
  @EnvironmentObject var emulator: Emulator
  @AppStorage("showKeyboard") private var showKeyboard = true
  @AppStorage("fullScreen") private var fullScreen = false
  @State private var opening = false
  @State private var about = false
  @State private var menu: OpenMenu?

  var body: some View {
    GeometryReader { window in
      let insets = window.safeAreaInsets
      /* In full screen up to the edges of the screen */
      let height = window.size.height +
        (fullScreen ? insets.top + insets.bottom : 0)
      /* Higher in landscape, and the picture would have to be smaller */
      let share: CGFloat = fullScreen ? 0.39 : height > 900 ? 0.4355 : 0.42
      let keyboardHeight = min(KeyboardView.height,
                               window.size.width / KeyboardView.aspect,
                               height * share)

      ZStack(alignment: .topLeading) {
        VStack(spacing: 0) {
          if !fullScreen { bar }
          picture(insets: insets)
          if showKeyboard {
            KeyboardView()
              .frame(width: keyboardHeight * KeyboardView.aspect,
                     height: keyboardHeight)
              .frame(maxWidth: .infinity)
              /* The home indicator is under the keys, not on them */
              .padding(.bottom, fullScreen ? insets.bottom : 0)
              .background(Color(uiColor: KeyboardUIView.ground))
          }
        }
        .ignoresSafeArea(edges: fullScreen ? .all : [])
        if let menu = menu, !fullScreen {
          opened(menu, in: window.size)
        }
      }
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
    .statusBarHidden(fullScreen)
    .persistentSystemOverlays(.hidden)
    /* The keys are near the edge: a swipe there isn't to leave at once */
    .defersSystemGestures(on: fullScreen ? .bottom : [])
    .sheet(isPresented: $about, onDismiss: { emulator.wait(false) }) {
      AboutView()
    }
    .fileImporter(isPresented: $opening, allowedContentTypes: [.data]) {
      switch $0 {
      case .success(let url):
        emulator.open(url)
      case .failure(let error):
        emulator.message = Message(title: T("Error"),
                                   text: error.localizedDescription)
      }
    }
    .alert(item: $emulator.message) {
      Alert(title: Text($0.title), message: Text($0.text),
            dismissButton: .default(Text(T("OK"))))
    }
  }

  /* The picture and what is on it */
  private func picture(insets: EdgeInsets) -> some View {
    ZStack {
      ScreenView()
      if emulator.paused {
        Text(T("Paused"))
          .font(.title2.bold())
          .padding(12)
          .background(.black.opacity(0.7),
                      in: RoundedRectangle(cornerRadius: 10))
          .foregroundColor(.white)
          .allowsHitTesting(false)
      }
      if fullScreen {
        HStack(spacing: 6) {
          keyboardButton
          BarButton(label: "Leave full screen") { fullScreen = false } icon: {
            Image(systemName: "arrow.down.right.and.arrow.up.left")
          }
        }
        .padding(.horizontal, 8)
        .background(.black.opacity(0.5), in: Capsule())
        .opacity(0.7)
        .padding(6)
        .padding(.top, insets.top)
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: .topTrailing)
      }
    }
  }

  private var keyboardButton: some View {
    BarButton(label: "Keyboard", on: showKeyboard, font: 24) {
      showKeyboard.toggle()
    } icon: {
      Image(systemName: "keyboard")
    }
  }

  private var bar: some View {
    HStack(spacing: 6) {
      Button { menu = .files } label: {
        Label { Text(T("Open")) } icon: {
          Image(systemName: "folder").font(.system(size: 25))
        }
          .frame(minHeight: 44)
          .contentShape(Rectangle())
      }
      .padding(.trailing, 14)
      Text("ZX81 (16K)").foregroundColor(.white)

      Spacer()

      BarButton(label: emulator.paused ? "Continue" : "Pause") {
        emulator.togglePause()
      } icon: {
        Image(systemName: emulator.paused ? "play.fill" : "pause.fill")
      }
      keyboardButton
      BarButton(label: "Full screen") { fullScreen = true } icon: {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
      }
      BarButton(label: "More") { menu = .more } icon: {
        Image(systemName: "ellipsis.circle")
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 3)
    .tint(.white)
    .background(Color(white: 0.15))
  }

  // MARK: Menus

  /* The menus of the system have small letters that can't be changed */
  private enum OpenMenu { case files, more }

  private func opened(_ which: OpenMenu, in window: CGSize) -> some View {
    let width = min(window.width - 16, 330)
    let left = which == .more ? window.width - width - 12 : 12
    return ZStack(alignment: .topLeading) {
      /* A tap elsewhere closes it */
      Color.black.opacity(0.01)
        .contentShape(Rectangle())
        .onTapGesture { menu = nil }
        .accessibilityLabel(T("Cancel"))
        .accessibilityAddTraits(.isButton)
      ViewThatFits(in: .vertical) {
        rows(of: which)
        ScrollView { rows(of: which) }
      }
      .frame(width: width)
      .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
      .overlay(RoundedRectangle(cornerRadius: 14)
        .stroke(Color(white: 1, opacity: 0.2)))
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .shadow(color: .black.opacity(0.6), radius: 14, y: 6)
      .padding(.top, 48)
      .padding(.bottom, 8)
      .padding(.leading, max(8, left))
    }
    .accessibilityAddTraits(.isModal)
  }

  @ViewBuilder private func rows(of which: OpenMenu) -> some View {
    switch which {
    case .files:
      VStack(spacing: 0) {
        MenuRow(T("Open a file"), icon: "folder") {
          menu = nil
          opening = true
        }
        if !emulator.recent.isEmpty {
          MenuLine()
          Text(T("Recent files"))
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
          ForEach(emulator.recent) { file in
            MenuRow(file.name, icon: "doc.text") {
              menu = nil
              emulator.open(file)
            }
          }
          MenuLine()
          MenuRow(T("Clear the list"), icon: "trash") {
            menu = nil
            emulator.forgetRecent()
          }
        }
      }
      .padding(.vertical, 6)
    case .more:
      VStack(spacing: 0) {
        MenuRow(T("Reset"), icon: "arrow.counterclockwise") {
          menu = nil
          emulator.reset()
        }
        MenuLine()
        MenuRow(T("About"), icon: "info.circle") {
          menu = nil
          emulator.wait(true)
          about = true
        }
      }
      .padding(.vertical, 6)
    }
  }
}

private struct MenuLine: View {
  var body: some View {
    Divider().padding(.horizontal, 16).padding(.vertical, 4)
  }
}

/* With the letters of the toolbar */
private struct MenuRow: View {
  let text: String
  let icon: String?
  let action: () -> Void

  init(_ text: String, icon: String? = nil,
       action: @escaping () -> Void) {
    self.text = text
    self.icon = icon
    self.action = action
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        ZStack {
          if let icon = icon { Image(systemName: icon) }
        }
        .frame(width: 26)
        Text(text)
          .lineLimit(1)
          .truncationMode(.middle)
        Spacer(minLength: 0)
      }
      .font(.body)
      .foregroundColor(.white)
      .padding(.horizontal, 16)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(MenuRowStyle())
  }
}

private struct MenuRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background(Color(white: 1, opacity: configuration.isPressed ? 0.15 : 0))
  }
}

/* An icon that is easy to hit with a finger: Apple asks for 44 points */
private struct BarButton<Icon: View>: View {
  static var size: CGFloat { 44 }

  let label: String
  var on = false
  /* The symbols are drawn about 32 points wide; the wide ones need a smaller
     font for that */
  var font: CGFloat = 27
  let action: () -> Void
  @ViewBuilder let icon: () -> Icon

  var body: some View {
    Button(action: action) {
      icon()
        .font(.system(size: font))
        .foregroundColor(.white)
        .frame(width: Self.size, height: Self.size)
        .background(Color(white: 1, opacity: on ? 0.22 : 0),
                    in: RoundedRectangle(cornerRadius: 9))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(T(label))
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

/* Which build of the application this is */
private struct Build {
  let version, core, built, system: String

  init() {
    let info = { (key: String) in
      Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?"
    }
    version = info("CFBundleShortVersionString") +
              " (" + info("CFBundleVersion") + ")"
    core = "81-libretro " + String(cString: zx81_ios_core_version())

    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd"
    var date = info("ZX81BuildDate")
    if let day = format.date(from: date) {
      let local = DateFormatter()
      local.locale = Locale(identifier: hungarian ? "hu" : "en")
      local.dateStyle = .medium
      date = local.string(from: day)
    }
    built = date + " · " + info("ZX81Commit")
    system = UIDevice.current.systemName + " " + UIDevice.current.systemVersion
  }

  struct Row: Identifiable {
    let id, value: String
  }

  var rows: [Row] {
    [Row(id: T("Application"), value: version),
     Row(id: T("Core"), value: core),
     Row(id: T("Built"), value: built), Row(id: T("System"), value: system)]
  }

  var text: String {
    rows.map { $0.id + ": " + $0.value }.joined(separator: "\n")
  }
}

struct AboutView: View {
  @Environment(\.dismiss) private var dismiss
  @State private var copied = false
  private let build = Build()

  private var licence: String {
    guard let url = Bundle.main.url(forResource: "COPYING",
                                    withExtension: nil),
          let text = try? String(contentsOf: url, encoding: .utf8) else {
      return ""
    }
    return text
  }

  var body: some View {
    NavigationStack {
      List {
        Section {
          HStack(spacing: 16) {
            Image("Logo").resizable()
              .frame(width: 72, height: 72)
              .clipShape(RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
              Text(T("ZX81 for the iPad")).font(.title2.bold())
              Text(String(format: T("Version %@"), build.version))
              Text(T("Hungarian edition for the iPad, test version"))
                .font(.subheadline).foregroundColor(.secondary)
            }
          }
          .padding(.vertical, 6)
        }
        Section {
          ForEach(build.rows) { row in
            LabeledContent(row.id, value: row.value)
          }
          Button(copied ? T("Copied") : T("Copy these data")) {
            UIPasteboard.general.string = build.text
            copied = true
          }
        }
        Section {
          Text("81-libretro (EightyOne)").font(.headline)
          Text("EightyOne: © 2003–2006 Michael D Wynne\n81-libretro: leiradel, libretro\n© 2026 Viktor318")
          Text(T("Free software under the GNU General Public License, version 3 or later, without any warranty."))
          Text(T("The ROM of the ZX81 is the copyright of its owner."))
        }
        Link(T("Source code"),
             destination: URL(string:
               "https://github.com/Viktor318/zx81-ios")!)
        NavigationLink(T("Licence")) {
          ScrollView {
            Text(licence).font(.footnote.monospaced()).padding()
          }
          .navigationTitle(T("Licence"))
        }
      }
      .navigationTitle(T("About"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) {
          Text(T("About")).font(.title2.bold())
        }
        ToolbarItem(placement: .confirmationAction) {
          Button(T("OK")) { dismiss() }
        }
      }
    }
  }
}
