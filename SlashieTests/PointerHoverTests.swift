import SwiftUI
import Testing

@testable import Slashie

@MainActor struct PointerHoverTests {
  /// A window that is never shown, with a pointer and a key status the test sets.
  private final class Window: NSWindow {
    var pointer = CGPoint.zero
    var isKey = true
    override var mouseLocationOutsideOfEventStream: NSPoint { pointer }
    override var isKeyWindow: Bool { isKey }
  }

  @Observable final class Hover { var isOn = false }

  private let hover = Hover()
  private let window: Window
  private let scrollView: NSScrollView

  /// A 100 pt square at the top of a page that scrolls, with the pointer over it.
  init() throws {
    window = Window(
      contentRect: CGRect(x: 0, y: 0, width: 100, height: 300), styleMask: .borderless,
      backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    let hover = hover
    let content = NSHostingView(
      rootView: ScrollView {
        Color.clear
          .frame(height: 100)
          .trackHover(
            Binding {
              hover.isOn
            } set: {
              hover.isOn = $0
            }
          )
          .padding(.bottom, 900)
      })
    window.contentView = content
    window.layoutIfNeeded()
    scrollView = try #require(Self.descendant(of: content))
    window.pointer = CGPoint(x: 50, y: 250)
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
  }

  private static func descendant<View: NSView>(of view: NSView) -> View? {
    view as? View ?? view.subviews.lazy.compactMap { descendant(of: $0) }.first
  }

  @Test func `a view that scrolls from under a still pointer loses its hover`() {
    #expect(hover.isOn)

    scrollView.contentView.scroll(to: CGPoint(x: 0, y: 200))

    #expect(!hover.isOn)
  }

  @Test func `a press released off a view ends its hover, with no exit event`() throws {
    window.pointer = CGPoint(x: 50, y: 50)
    #expect(hover.isOn)

    NSApp.sendEvent(
      try #require(
        NSEvent.mouseEvent(
          with: .leftMouseUp, location: window.pointer, modifierFlags: [], timestamp: 0,
          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
          pressure: 0)))

    #expect(!hover.isOn)
  }

  @Test func `a window that stops being key drops its hover until it is key again`() {
    window.isKey = false
    NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
    #expect(!hover.isOn)

    window.isKey = true
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
    #expect(hover.isOn)
  }
}
