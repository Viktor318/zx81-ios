/* Sound.swift: The sound of the ZX81 on the iPad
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

import AVFoundation

/* Only for the main thread. Without a sound output the machine goes on
   without sound: it doesn't wait for it. */
final class Sound: NSObject {
  private var output: AVAudioEngine?
  private var wanted = false
  private var retry: Timer?

  override init() {
    super.init()
    let center = NotificationCenter.default
    center.addObserver(self, selector: #selector(interrupted),
                       name: AVAudioSession.interruptionNotification,
                       object: nil)
    /* Other headphones, or the sound system of the iPad was restarted */
    center.addObserver(self, selector: #selector(changed),
                       name: .AVAudioEngineConfigurationChange, object: nil)
    center.addObserver(self, selector: #selector(changed),
                       name: AVAudioSession.mediaServicesWereResetNotification,
                       object: nil)
  }

  func run(_ run: Bool) {
    wanted = run
    if run {
      if output?.isRunning != true { restart() }
    } else {
      stop()
    }
  }

  private func stop() {
    retry?.invalidate()
    retry = nil
    output?.stop()
    output = nil
  }

  private func restart() {
    stop()
    do {
      let session = AVAudioSession.sharedInstance()
      /* Sound also with the ringer off */
      try session.setCategory(.playback)
      try session.setActive(true)
      let output = AVAudioEngine()
      let source = Sound.source()
      output.attach(source)
      output.connect(source, to: output.mainMixerNode, format: Sound.format)
      try output.start()
      self.output = output
    } catch {
      NSLog("ZX81: no sound yet: \(error)")
      retry = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) {
        [weak self] _ in
        if let self = self, self.wanted { self.restart() }
      }
    }
  }

  private static let format = AVAudioFormat(
    standardFormatWithSampleRate: Double(ZX81_IOS_SOUND_RATE), channels: 2)!

  /* What is read at once, left and right. The output may not wait for memory,
     so it is there from the beginning, and only one output runs at a time. */
  private static let most = 1024
  private static let samples =
    UnsafeMutablePointer<Int16>.allocate(capacity: 2 * most)

  private static func source() -> AVAudioSourceNode {
    let samples = self.samples, most = self.most
    return AVAudioSourceNode(format: format) { _, _, count, list in
      let buffers = UnsafeMutableAudioBufferListPointer(list)
      let frames = Int(count)
      var done = 0
      while done < frames {
        let part = min(most, frames - done)
        zx81_ios_read_sound(samples, part)
        for (side, buffer) in buffers.enumerated() {
          guard let data = buffer.mData?.assumingMemoryBound(to: Float.self)
          else { continue }
          for i in 0..<part {
            data[done + i] = Float(samples[2 * i + min(side, 1)]) / 32768
          }
        }
        done += part
      }
      return noErr
    }
  }

  // MARK: What the iPad does

  /* A call or another application takes the sound, and gives it back */
  @objc private func interrupted(_ notification: Notification) {
    guard let value = notification.userInfo?[
            AVAudioSessionInterruptionTypeKey] as? UInt,
          value == AVAudioSession.InterruptionType.ended.rawValue
    else { return }
    changed(notification)
  }

  @objc private func changed(_ notification: Notification) {
    DispatchQueue.main.async {
      if self.wanted && self.output?.isRunning != true { self.restart() }
    }
  }
}
