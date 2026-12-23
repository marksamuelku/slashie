import SwiftUI
import Testing

@testable import Slashie

@MainActor struct CheckboxRowTests {
  @Observable final class Model { var isOn = false }

  private let model = Model()

  /// Clicks at `x` in a 400 pt wide row holding an icon, a name and open space.
  private func click(at x: Double, isDisabled: Bool = false) throws {
    struct Row: View {
      @Bindable var model: Model
      var body: some View {
        CheckboxRow(name: "Notes", detail: "", isOn: $model.isOn, minHeight: 44) {
          Image(systemName: "note").frame(width: 28)
          Text("Notes")
        }
        .frame(width: 400)
      }
    }
    // SwiftUI takes clicks only in a window that is ordered in: this one is off every screen, and
    // never key.
    let window = NSWindow(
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
            with: type, location: CGPoint(x: x, y: 22), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
      RunLoop.main.run(until: .now + 0.02)
    }
  }

  @Test(arguments: [("the checkbox", 8), ("the icon", 40), ("the name", 75), ("open space", 380)])
  func `a click anywhere on the row toggles it once`(place: String, x: Double) throws {
    try click(at: x)
    #expect(model.isOn)
    try click(at: x)
    #expect(!model.isOn)
  }

  @Test func `a disabled row ignores a click`() throws {
    try click(at: 75, isDisabled: true)
    #expect(!model.isOn)
  }
}
