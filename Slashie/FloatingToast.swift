import SwiftUI

/// The "Opening …" toast at the bottom-right of the screen, while the hub window's toast corner
/// isn't in view. A non-activating panel, so the app the person is in keeps focus.
@MainActor final class FloatingToast {
  // Fixed, with the toast pinned to its bottom-right corner: failures arrive after it shows and
  // widen it, and a panel resized to fit would grow off the screen's right edge.
  nonisolated static let size = CGSize(width: 560, height: 160)

  private let panel = NSPanel(
    contentRect: CGRect(origin: .zero, size: size),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)

  init(hub: Hub) {
    let content = NSHostingView(rootView: Content(hub: hub))
    panel.contentView = content
    // Renders the empty toast now: rendered for the first time with a toast in it, the panel would
    // show that toast with no transition.
    content.layoutSubtreeIfNeeded()
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.ignoresMouseEvents = true
    panel.hidesOnDeactivate = false
    panel.canHide = false
    // On the Space the person is on, over a full-screen app too.
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
  }

  /// An on-screen window, bounds in CG's coordinates (from the primary screen's top-left corner).
  struct Window {
    let number: Int
    let layer: Int
    let bounds: CGRect
  }

  /// The hub window's toast would go unseen: the window is closed, minimised, hidden or on another
  /// Space, its toast corner is off the screen or under the Dock or menu bar, or a window in front
  /// of it overlaps that corner. A window's occlusion state can't tell: it stays visible under
  /// another app's window of the same size. `panel` is the one already made, if any.
  static func floats(panel: FloatingToast?) -> Bool {
    let info =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    return floats(
      hub: NSApp.windows.first { $0.identifier?.rawValue == "hub" }?.windowNumber,
      windows: info.compactMap {
        guard let number = $0[kCGWindowNumber as String] as? Int,
          let layer = $0[kCGWindowLayer as String] as? Int,
          let bounds = $0[kCGWindowBounds as String] as? NSDictionary,
          let rect = CGRect(dictionaryRepresentation: bounds)
        else { return nil }
        return Window(number: number, layer: layer, bounds: rect)
      },
      screens: NSScreen.screens.map {
        WindowLayout.flipped(
          $0.visibleFrame, primaryHeight: NSScreen.screens[0].frame.height)
      },
      panel: panel?.panel.windowNumber)
  }

  /// `windows` lists the on-screen windows front to back; `hub` is the hub window's number;
  /// `screens` are the screens' visible frames. All in CG's coordinates. `panel` is this panel's
  /// window number: still on screen from the last toast, its clear part would count as a cover.
  nonisolated static func floats(hub: Int?, windows: [Window], screens: [CGRect], panel: Int?)
    -> Bool
  {
    guard let index = windows.firstIndex(where: { $0.number == hub }) else { return true }
    let frame = windows[index].bounds
    // The toast sits 24 pt in from the corner, about 44 pt tall and up to the panel's width less
    // its padding, since failures widen it after this check.
    let width = min(size.width, frame.width)
    let corner = CGRect(x: frame.maxX - width, y: frame.maxY - 96, width: width, height: 96)
    guard screens.contains(where: { $0.contains(corner) }) else { return true }
    // The Dock, the menu bar and anything above them draw over every window; the visible frames
    // already leave them out.
    let dock = Int(CGWindowLevelForKey(.dockWindow))
    return windows[..<index].contains {
      $0.number != panel && $0.layer < dock && $0.bounds.intersects(corner)
    }
  }

  func show() {
    guard let screen = NSScreen.main else { return }
    panel.setFrameOrigin(
      CGPoint(x: screen.visibleFrame.maxX - Self.size.width, y: screen.visibleFrame.minY))
    panel.orderFrontRegardless()
  }

  func hide() {
    panel.orderOut(nil)
  }

  private struct Content: View {
    let hub: Hub
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
      ZStack {
        if let toast = hub.toast {
          ZStack {
            if toast.floats {
              OpenToastView(toast: toast)
                .transition(.opacity)
            }
          }
          .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .padding(24)
      .frame(
        width: FloatingToast.size.width, height: FloatingToast.size.height,
        alignment: .bottomTrailing
      )
      .animation(.easeOut(duration: 0.18), value: hub.toast?.id)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: hub.toast?.floats)
    }
  }
}
