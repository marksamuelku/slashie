import Sparkle
import SwiftUI

/// The menu bar item: a left click shows the popover, a right-click or a Control-click the menu.
/// AppKit's, not a `MenuBarExtra`, which has no menu beside its window
/// (docs/decisions/0018-menu-bar-item-with-nsstatusitem.md).
@MainActor final class MenuBarItem: NSObject {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  // Titled, with its title bar hidden, for the system's own corners, border and shadow.
  // Non-activating: the popover takes the keys without bringing Slashie's windows forward.
  private let panel = NSPanel(
    contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
    backing: .buffered, defer: true)
  private let menu: NSMenu
  private let hub: Hub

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

    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.isMovable = false
    panel.level = .popUpMenu
    panel.animationBehavior = .none
    panel.hidesOnDeactivate = false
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
        .background(PopoverMaterial())
        .onExitCommand { [weak self] in self?.closePopover() })
    // The hidden title bar would push the content down.
    content.safeAreaRegions = []
    // The panel follows the content's height as the filter changes it.
    panel.contentViewController = content
    panel.layoutIfNeeded()
    panel.setFrameTopLeftPoint(
      CGPoint(
        x: min(itemFrame.minX, screen.visibleFrame.maxX - panel.frame.width - 8),
        y: itemFrame.minY - 4))
    panel.makeKeyAndOrderFront(nil)
    // On the next turn: the button clears its highlight once its action returns.
    DispatchQueue.main.async { button.highlight(self.panel.isVisible) }
  }

  private func closePopover() {
    panel.orderOut(nil)
    item.button?.highlight(false)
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
      NSApp.activate()
    }
    Button("Capture Current Session…") {
      openWindow(id: "hub")
      NSApp.activate()
      hub.requestCapture(saveTo: nil)
    }
    .disabled(hub.isPresenting)
    Divider()
    Button("Settings…") {
      openSettings()
      NSApp.activate()
    }
    CheckForUpdatesButton(updater: updater)
    Divider()
    Button("Quit Slashie") { NSApp.terminate(nil) }
  }
}

private struct PopoverMaterial: NSViewRepresentable {
  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .popover
    // Active although Slashie isn't: an inactive material turns opaque.
    view.state = .active
    return view
  }

  func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
