import Sparkle
import SwiftUI

/// The menu bar item: a left click shows the popover, a right-click or a Control-click the menu.
/// AppKit's, not a `MenuBarExtra`, which has no menu beside its window
/// (docs/decisions/0018-menu-bar-item-with-nsstatusitem.md).
@MainActor final class MenuBarItem: NSObject {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  // Non-activating: the popover takes the keys without bringing Slashie's windows forward.
  // Borderless: a hidden title bar still adds its height to the panel.
  private let panel = KeyPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: true)
  private let menu: NSMenu
  private let hub: Hub
  /// Where the panel's top-left corner stays while the filter changes its height.
  private var topLeft = CGPoint.zero

  var title = "" {
    didSet { item.button?.title = title }
  }

  init(hub: Hub, updater: SPUUpdater) {
    self.hub = hub
    menu = NSHostingMenu(rootView: MenuBarMenu(hub: hub, updater: updater))
    super.init()
    item.button?.image = NSImage(resource: .menuBarIcon)
    item.button?.image?.accessibilityDescription = AppInfo.name
    item.button?.imagePosition = .imageLeading
    item.button?.target = self
    item.button?.action = #selector(clicked)
    item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

    panel.identifier = NSUserInterfaceItemIdentifier("menu-bar-popover")
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.animationBehavior = .none
    panel.hidesOnDeactivate = false
    // Showing a window that can hide brings a hidden Slashie's other windows back with it.
    panel.canHide = false
    panel.allowsToolTipsWhenApplicationIsInactive = true
    // On the Space the person is on, over a full-screen app too.
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    // A click anywhere else closes it.
    NotificationCenter.default.addObserver(
      forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.closePopover() }
    }
  }

  nonisolated static func opensMenu(
    _ type: NSEvent.EventType?, modifiers: NSEvent.ModifierFlags
  ) -> Bool {
    type == .rightMouseUp || (type == .leftMouseUp && modifiers.contains(.control))
  }

  @objc private func clicked() {
    let event = NSApp.currentEvent
    if Self.opensMenu(event?.type, modifiers: event?.modifierFlags ?? []) {
      closePopover()
      // Set only while it shows: with a menu set, a left click opens it too.
      item.menu = menu
      item.button?.performClick(nil)
      item.menu = nil
    } else if panel.isVisible {
      closePopover()
    } else {
      showPopover()
    }
  }

  private func showPopover() {
    guard let button = item.button, let itemFrame = button.window?.frame,
      let screen = button.window?.screen
    else { return }
    // New each time, so the field opens empty.
    let content = NSHostingController(
      rootView: MenuBarPopover(hub: hub, dismiss: { [weak self] in self?.closePopover() })
        .modifier(PopoverBackground())
        .onExitCommand { [weak self] in self?.closePopover() }
        // On the next turn: resizing the window inside its own layout pass lays it out again.
        .onGeometryChange(for: CGSize.self, of: \.size) { [weak self] size in
          DispatchQueue.main.async { self?.fit(size) }
        })
    // Sized by `fit`, which keeps the top edge under the item.
    content.sizingOptions = []
    let size = content.sizeThatFits(in: screen.visibleFrame.size)
    topLeft = CGPoint(
      x: min(itemFrame.minX, screen.visibleFrame.maxX - size.width - 8), y: itemFrame.minY - 2)
    panel.contentViewController = content
    fit(size)
    // Set by `make screenshots`, which runs while the person types in another app.
    if UserDefaults.standard.bool(forKey: "popoverLeavesKeys") {
      panel.orderFrontRegardless()
    } else {
      panel.makeKeyAndOrderFront(nil)
    }
    // On the next turn: the button clears its highlight once its action returns.
    DispatchQueue.main.async { button.highlight(self.panel.isVisible) }
  }

  private func fit(_ size: CGSize) {
    panel.setFrame(
      CGRect(origin: CGPoint(x: topLeft.x, y: topLeft.y - size.height), size: size), display: true)
    // The shadow follows the content's rounded corners, drawn at the last size.
    panel.invalidateShadow()
  }

  private func closePopover() {
    panel.orderOut(nil)
    item.button?.highlight(false)
  }

  private final class KeyPanel: NSPanel {
    // A borderless panel refuses key status by default, and with it the filter field's keys.
    override var canBecomeKey: Bool { true }
  }
}

/// On macOS 26 and later, the look a `MenuBarExtra` window has there.
private struct PopoverBackground: ViewModifier {
  func body(content: Content) -> some View {
    let shape = RoundedRectangle(cornerRadius: 16)
    // Without it, the window behind the popover sets how readable its text is: 2.6:1 for secondary
    // text in dark over a white one (docs/decisions/0025-layer-under-the-popovers-text.md).
    let content = content.background(Color(nsColor: .windowBackgroundColor).opacity(0.6), in: shape)
    if #available(macOS 26, *) {
      content
        .glassEffect(.regular, in: shape)
        // The glass draws a faint shadow past its corners, which the window's own shadow would
        // trace as a dark square edge.
        .clipShape(shape)
    } else {
      content.background(PanelMaterial(material: .popover, radius: 16))
    }
  }
}

private struct MenuBarMenu: View {
  let hub: Hub
  let updater: SPUUpdater

  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  var body: some View {
    Button("Open Slashie Window") {
      openWindow(id: "hub")
      NSApp.bringForward()
    }
    Button("Capture Current Session…") {
      openWindow(id: "hub")
      NSApp.bringForward()
      hub.requestCapture(saveTo: nil)
    }
    .disabled(hub.isPresenting)
    Divider()
    Button("Settings…") {
      openSettings()
      NSApp.bringForward()
    }
    CheckForUpdatesButton(updater: updater)
    Divider()
    Button("Quit Slashie") { NSApp.terminate(nil) }
  }
}
