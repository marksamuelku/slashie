import SwiftUI
import Testing

@testable import Slashie

@MainActor struct CheckboxRowTests {
  @Observable final class Model { var isOn = false }

  private let model = Model()

  /// Not key though it could be, as when another app is in front: SwiftUI then ignores some clicks.
  private final class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
  }

  private struct Row: View {
    @Bindable var model: Model
    var body: some View {
      CheckboxRow(name: "Notes", detail: "", isOn: $model.isOn, height: 44) {
        Image(systemName: "note").frame(width: 28)
        VStack(alignment: .leading, spacing: 1) {
          Text("Notes")
          Text("Shopping list").font(.subheadline)
        }
      }
      .frame(width: 400)
    }
  }

  /// Clicks in a 400 × 44 pt row holding an icon, a name over a window title, and open space.
  private func click(at point: CGPoint, isDisabled: Bool = false) throws {
    // SwiftUI takes clicks only in a window that is ordered in: this one is off every screen, and
    // never key.
    let window = KeyableWindow(
      contentRect: CGRect(x: -9000, y: -9000, width: 400, height: 44), styleMask: .borderless,
      backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: Row(model: model).disabled(isDisabled))
    window.orderBack(nil)
    defer { window.close() }
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      window.sendEvent(
        try #require(
          NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
      RunLoop.main.run(until: .now + 0.02)
    }
  }

  @Test(arguments: [
    ("the checkbox", CGPoint(x: 8, y: 22)), ("above the checkbox", CGPoint(x: 8, y: 41)),
    ("below the checkbox", CGPoint(x: 8, y: 3)),
    ("between checkbox and icon", CGPoint(x: 18, y: 22)),
    ("the icon", CGPoint(x: 40, y: 22)), ("the name", CGPoint(x: 75, y: 28)),
    ("open space", CGPoint(x: 380, y: 22)),
  ])
  func `a click anywhere on the row toggles it once`(place: String, point: CGPoint) throws {
    try click(at: point)
    #expect(model.isOn)
    try click(at: point)
    #expect(!model.isOn)
  }

  @Test(arguments: [CGPoint(x: 18, y: 22), CGPoint(x: 75, y: 28)])
  func `a disabled row ignores a click`(point: CGPoint) throws {
    try click(at: point, isDisabled: true)
    #expect(!model.isOn)
  }

  @Test func `the checkbox is centred beside two lines`() throws {
    let host = NSHostingView(rootView: Row(model: model))
    host.frame = CGRect(x: 0, y: 0, width: 400, height: 44)
    host.layoutSubtreeIfNeeded()
    let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: image)
    let scale = Double(image.pixelsHigh) / 44
    // The checkbox alone is in the row's first 16 pt.
    let drawn = (0..<image.pixelsHigh).filter { y in
      (0..<Int(16 * scale)).contains { (image.colorAt(x: $0, y: y)?.alphaComponent ?? 0) > 0.05 }
    }
    let middle = Double(try #require(drawn.first) + #require(drawn.last) + 1) / 2 / scale
    #expect(abs(middle - 22) <= 1, "\(middle)")
  }
}
