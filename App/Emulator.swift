/* Emulator.swift: The state of the emulator for the user interface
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

/* Shown in an alert */
struct Message: Identifiable {
  let id = UUID()
  let title: String
  let text: String
}

final class Emulator: NSObject, ObservableObject {
  @Published private(set) var paused = false
  @Published var message: Message?
  @Published private(set) var recent = RecentFiles.load()

  /* The view that shows the picture */
  weak var screen: ScreenUIView? {
    /* A new view needs the picture also if nothing changes on it */
    didSet { serial = 0 }
  }

  private var started = false
  private var active = true
  /* A window is open in front of the picture */
  private var waiting = false
  /* The name of the file opened last, for the messages */
  private var opened = ""
  private var link: CADisplayLink?
  private let sound = Sound()
  private var pixels = [UInt32](
    repeating: 0, count: Int(ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT))
  private var serial: UInt32 = 0

  // MARK: Start and stop

  func start() {
    guard !started else { return }
    started = true
    if zx81_ios_start() != 0 { failed() }

    let link = CADisplayLink(target: LinkTarget(self),
                             selector: #selector(LinkTarget.tick))
    link.preferredFrameRateRange =
      CAFrameRateRange(minimum: 50, maximum: 60, preferred: 60)
    link.add(to: .main, forMode: .common)
    self.link = link
    updatePause()
  }

  /* In the background the emulation waits */
  func setActive(_ active: Bool) {
    guard self.active != active else { return }
    self.active = active
    if !active { zx81_ios_release_all() }
    updatePause()
  }

  func togglePause() {
    paused.toggle()
    updatePause()
  }

  func wait(_ waiting: Bool) {
    guard self.waiting != waiting else { return }
    self.waiting = waiting
    if waiting { zx81_ios_release_all() }
    updatePause()
  }

  private func updatePause() {
    let run = active && !paused && !waiting
    zx81_ios_set_paused(run ? 0 : 1)
    link?.isPaused = !active
    if started { sound.run(run) }
    UIApplication.shared.isIdleTimerDisabled = run
  }

  // MARK: Picture and events

  fileprivate func tick() {
    if zx81_ios_copy_frame(&pixels, &serial) != 0 {
      screen?.show(pixels, width: Int(ZX81_IOS_WIDTH),
                   height: Int(ZX81_IOS_HEIGHT))
    }

    while true {
      let event = zx81_ios_poll_event()
      if event == ZX81_IOS_EVENT_NONE { break }
      handle(event)
    }
  }

  private func handle(_ event: zx81_ios_event) {
    NSLog("ZX81: event \(event.rawValue)")
    switch event {
    case ZX81_IOS_EVENT_UNREADABLE:
      complain("The file couldn't be read: %@", opened)
    case ZX81_IOS_EVENT_NOT_PROGRAM:
      complain("This isn't a program for the ZX81: %@", opened)
    case ZX81_IOS_EVENT_TOO_LARGE:
      complain("This program needs more than 16K of memory: %@", opened)
    case ZX81_IOS_EVENT_FAILED:
      failed()
    default:
      break
    }
  }

  private func complain(_ text: String, _ name: String) {
    message = Message(title: T("Error"), text: String(format: T(text), name))
  }

  private func failed() {
    message = Message(title: T("Error"),
                      text: T("The ZX81 couldn't be started."))
  }

  // MARK: Requests

  func reset() {
    if paused { togglePause() }
    zx81_ios_reset()
  }

  static var documents: URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
  }

  static func pathInDocuments(_ url: URL) -> String? {
    let path = url.standardizedFileURL.path
    let documents = Emulator.documents.standardizedFileURL.path + "/"
    guard path.hasPrefix(documents) else { return nil }
    return String(path.dropFirst(documents.count))
  }

  func open(_ url: URL) {
    /* The application may have been started with the file */
    start()
    /* What was opened is to be seen */
    if paused { togglePause() }
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }

    opened = url.lastPathComponent
    do {
      let path = try local(url).path
      remember(RecentFile(url))
      zx81_ios_open(path)
    } catch {
      complain("The file couldn't be read: %@", error.localizedDescription)
    }
  }

  /* The engine opens the file later and on another thread, when the right
     to read a file of another application may be gone: it gets a copy */
  private func local(_ url: URL) throws -> URL {
    if Emulator.pathInDocuments(url) != nil { return url }

    let manager = FileManager.default
    let folder = manager.temporaryDirectory
      .appendingPathComponent(UUID().uuidString)
    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
    let copy = folder.appendingPathComponent(url.lastPathComponent)
    var failure: Error?
    var coordination: NSError?
    /* Also downloads it if it is only in the cloud */
    NSFileCoordinator().coordinate(readingItemAt: url,
                                   error: &coordination) { source in
      do { try manager.copyItem(at: source, to: copy) }
      catch { failure = error }
    }
    if let error = failure ?? coordination { throw error }
    return copy
  }

  // MARK: Recent files

  private func remember(_ file: RecentFile?) {
    guard let file = file else { return }
    recent = Array(([file] + recent.filter { $0.id != file.id })
                     .prefix(RecentFiles.most))
    RecentFiles.save(recent)
  }

  func open(_ file: RecentFile) {
    if let url = file.url {
      open(url)
      return
    }
    recent.removeAll { $0.id == file.id }
    RecentFiles.save(recent)
    complain("The file is no longer there: %@", file.name)
  }

  func forgetRecent() {
    recent = []
    RecentFiles.save(recent)
  }
}

/* The display link keeps its target; the emulator isn't to be kept by it */
private final class LinkTarget: NSObject {
  weak var emulator: Emulator?
  init(_ emulator: Emulator) { self.emulator = emulator }
  @objc func tick() { emulator?.tick() }
}
