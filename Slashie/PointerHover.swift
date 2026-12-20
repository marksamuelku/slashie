import SwiftUI

extension View {
  /// Keeps `isHovered` true while the pointer is over this view in the key window. SwiftUI's
  /// `onHover` hears nothing while a mouse button is down, so a press dragged off a control would
  /// leave it lit until the pointer moves again.
  /// With `setsHand`, the tracker also sets the pointing hand, for where `pointerStyle` can't hold it.
  func trackHover(_ isHovered: Binding<Bool>, setsHand: Bool = false) -> some View {
    background {
      HoverTracker(isHovered: isHovered, setsHand: setsHand).accessibilityHidden(true)
    }
  }

  /// A hover layer and the pointing hand for a stock capsule button, whose style brings the pressed
  /// state. Goes inside `.disabled`, which turns both off.
  func capsuleHover(isProminent: Bool = false) -> some View {
    modifier(CapsuleHover(isProminent: isProminent))
  }
}

private struct CapsuleHover: ViewModifier {
  let isProminent: Bool

  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.colorScheme) private var colorScheme
  @State private var isHovered = false

  func body(content: Content) -> some View {
    let isLit = isEnabled && isHovered
    content
      // Not a layer over the accent fill: that would dim the white label too.
      .tint(isLit && isProminent ? Color.accentColor.mix(with: .black, by: 0.15) : nil)
      // The stock pressed state lightens the fill in dark, which would undo the hover's darker one.
      .environment(\.colorScheme, isLit && isProminent ? .light : colorScheme)
      .overlay {
        if isLit && !isProminent {
          Capsule()
            .fill(.primary.opacity(0.14))
            .allowsHitTesting(false)
        }
      }
      .trackHover($isHovered)
      // Not nil when disabled: the tile's hand would show through.
      .pointerStyle(isEnabled ? .link : .default)
  }
}

/// A button drawn by its label: the pointing hand, and a fill on hover and a stronger one while
/// pressed, over what the label has at rest.
struct HoverFillButtonStyle: ButtonStyle {
  let cornerRadius: CGFloat
  /// In the toolbar AppKit can put the arrow back over `pointerStyle`.
  var isInToolbar = false

  func makeBody(configuration: Configuration) -> some View {
    Fill(configuration: configuration, cornerRadius: cornerRadius, isInToolbar: isInToolbar)
  }

  private struct Fill: View {
    let configuration: Configuration
    let cornerRadius: CGFloat
    let isInToolbar: Bool

    @State private var isHovered = false

    var body: some View {
      let shape = RoundedRectangle(cornerRadius: cornerRadius)
      configuration.label
        .background {
          if configuration.isPressed {
            shape.fill(Color(nsColor: .systemFill))
          } else if isHovered {
            shape.fill(Color(nsColor: .tertiarySystemFill))
          }
        }
        .contentShape(shape)
        .trackHover($isHovered, setsHand: isInToolbar)
        .pointerStyle(.link)
    }
  }
}

private struct HoverTracker: NSViewRepresentable {
  @Binding var isHovered: Bool
  let setsHand: Bool

  func makeNSView(context: Context) -> HoverTrackingView { HoverTrackingView() }

  func updateNSView(_ view: HoverTrackingView, context: Context) {
    view.onChange = { isHovered = $0 }
    view.setsHand = setsHand
  }
}

final class HoverTrackingView: NSView {
  private static let mouseReleased = Notification.Name("HoverTrackingView.mouseReleased")
  /// One for every tracker. A press dragged off a view can end without its `mouseExited`, which then
  /// waits for the pointer's next move.
  private static let releaseMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) {
    NotificationCenter.default.post(name: mouseReleased, object: NSApp)
    return $0
  }

  var onChange: (Bool) -> Void = { _ in }
  var setsHand = false

  private var isHovered = false {
    didSet {
      if isHovered != oldValue { onChange(isHovered) }
    }
  }

  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    _ = Self.releaseMonitor
    observe(Self.mouseReleased, of: NSApp)
    // Each of these can change what is under a pointer that doesn't move: a sheet, the quick
    // switcher or another app takes the key status, and a scroll moves the tiles.
    observe(NSWindow.didBecomeKeyNotification, of: window)
    observe(NSWindow.didResignKeyNotification, of: window)
    observe(NSView.boundsDidChangeNotification, of: enclosingScrollView?.contentView)
  }

  private func observe(_ name: Notification.Name, of object: NSObject?) {
    NotificationCenter.default.removeObserver(self, name: name, object: nil)
    // With no object it would hear every window's.
    guard let object else { return }
    NotificationCenter.default.addObserver(
      self, selector: #selector(readPointer), name: name, object: object)
  }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(
      NSTrackingArea(
        rect: uncoveredRect,
        // Always active: the popover is key while another app is the active one. `readPointer` asks
        // for the key window.
        options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .enabledDuringMouseDrag],
        owner: self))
    if setsHand {
      // Its own area: AppKit refuses `cursorUpdate` in one that is always active.
      addTrackingArea(
        NSTrackingArea(
          rect: uncoveredRect, options: [.cursorUpdate, .activeInKeyWindow], owner: self))
    }
    readPointer()
  }

  override func mouseEntered(with event: NSEvent) { readPointer() }

  override func mouseExited(with event: NSEvent) {
    isHovered = false
    // Nothing on the empty toolbar sets the arrow again. Below it, the content sets its own pointer.
    if setsHand, let window,
      window.mouseLocationOutsideOfEventStream.y > window.contentLayoutRect.maxY
    {
      NSCursor.arrow.set()
    }
  }

  /// After a read below ends the hover, AppKit can still count the pointer as inside, and then it
  /// sends no `mouseEntered` when the pointer comes back.
  override func mouseMoved(with event: NSEvent) {
    readPointer()
    if setsHand && isHovered { NSCursor.pointingHand.set() }
  }

  override func cursorUpdate(with event: NSEvent) {
    if setsHand { NSCursor.pointingHand.set() } else { super.cursorUpdate(with: event) }
  }

  @objc private func readPointer() {
    guard let window else { return }
    isHovered =
      window.isKeyWindow
      && uncoveredRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
  }

  /// A scroll view reaches under the toolbar and the problem banner, where its tiles take no clicks.
  private var uncoveredRect: CGRect {
    // A view that doesn't clip has a visibleRect larger than itself.
    let visible = visibleRect.intersection(bounds)
    guard let scrollView = enclosingScrollView else { return visible }
    var uncovered = scrollView.bounds
    uncovered.origin.y += scrollView.contentInsets.top
    uncovered.size.height -= scrollView.contentInsets.top
    return visible.intersection(convert(uncovered, from: scrollView))
  }
}
