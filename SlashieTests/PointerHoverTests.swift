import SwiftUI
import Testing

@testable import Slashie

/// A 100 pt square at the top of a page that scrolls under a 40 pt bar, with the pointer over it.
///
/// Each test makes its own as a local, never a stored property of the suite: Swift Testing frees the
/// suite off the main thread, and a window whose last reference goes there waits for the main thread
/// to deallocate it. A SwiftUI update that runs before that aborts the test host.
@MainActor private final class HoveredPage {
  /// A window that is never shown, with a pointer and a key status the test sets.
  final class Window: NSWindow {
    var pointer = CGPoint.zero
    var isKey = true
    override var mouseLocationOutsideOfEventStream: NSPoint { pointer }
    override var isKeyWindow: Bool { isKey }
  }

  @Observable final class Hover { var isOn = false }

  let hover = Hover()
  let window: Window
  let scrollView: NSScrollView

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
      }
      .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 40) })
    window.contentView = content
    window.layoutIfNeeded()
    scrollView = try #require(Self.descendant(of: content))
    window.pointer = CGPoint(x: 50, y: 250)
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
  }

  static func descendant<View: NSView>(of view: NSView) -> View? {
    view as? View ?? view.subviews.lazy.compactMap { descendant(of: $0) }.first
  }

  func mouseEvent(_ type: NSEvent.EventType) throws -> NSEvent {
    try #require(
      NSEvent.mouseEvent(
        with: type, location: window.pointer, modifierFlags: [], timestamp: 0,
        windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0)
    )
  }
}

@MainActor struct PointerHoverTests {
  @Test func `a view that scrolls from under a still pointer loses its hover`() throws {
    let page = try HoveredPage()
    #expect(page.hover.isOn)

    page.scrollView.contentView.scroll(to: CGPoint(x: 0, y: 200))

    #expect(!page.hover.isOn)
  }

  @Test func `a view scrolled under a bar is lit only where the bar doesn't cover it`() throws {
    let page = try HoveredPage()
    let tracker: HoverTrackingView = try #require(HoveredPage.descendant(of: page.scrollView))
    page.scrollView.contentView.scroll(to: CGPoint(x: 0, y: 20))
    #expect(page.hover.isOn)

    page.window.pointer = CGPoint(x: 50, y: 280)
    tracker.mouseMoved(with: try page.mouseEvent(.mouseMoved))

    #expect(!page.hover.isOn)
  }

  @Test func `a press released off a view ends its hover, with no exit event`() throws {
    let page = try HoveredPage()
    page.window.pointer = CGPoint(x: 50, y: 50)
    #expect(page.hover.isOn)

    NSApp.sendEvent(try page.mouseEvent(.leftMouseUp))

    #expect(!page.hover.isOn)
  }

  @Test func `a pointer that comes back after a release off a view lights it, with no enter event`()
    throws
  {
    let page = try HoveredPage()
    let tracker: HoverTrackingView = try #require(HoveredPage.descendant(of: page.scrollView))
    tracker.updateTrackingAreas()
    let inside = page.window.pointer
    page.window.pointer = CGPoint(x: 50, y: 50)
    NSApp.sendEvent(try page.mouseEvent(.leftMouseUp))
    #expect(!page.hover.isOn)

    page.window.pointer = inside
    #expect(tracker.trackingAreas.contains { $0.options.contains(.mouseMoved) })
    tracker.mouseMoved(with: try page.mouseEvent(.mouseMoved))

    #expect(page.hover.isOn)
  }

  @Test func `a window that stops being key drops its hover until it is key again`() throws {
    let page = try HoveredPage()
    page.window.isKey = false
    NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: page.window)
    #expect(!page.hover.isOn)

    page.window.isKey = true
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: page.window)
    #expect(page.hover.isOn)
  }
}
