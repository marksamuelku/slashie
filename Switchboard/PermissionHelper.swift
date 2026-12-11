import AppKit

/// A permission the person grants by adding Switchboard to a list in System Settings. Automation
/// isn't one: macOS asks for it itself, and its list takes no dropped apps.
enum Permission {
  case fullDiskAccess
  case accessibility

  var settingsURL: URL {
    let pane =
      switch self {
      case .fullDiskAccess: "Privacy_AllFiles"
      case .accessibility: "Privacy_Accessibility"
      }
    return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!
  }

  func helperCopy(dragging: Bool) -> (title: String, subtitle: String) {
    if dragging {
      return ("Now drop it here", "Then confirm with Touch ID or your password.")
    }
    let list =
      switch self {
      case .fullDiskAccess: "Full Disk Access"
      case .accessibility: "Accessibility"
      }
    return ("Drag Switchboard into Settings", "Drop it on the \(list) list.")
  }

  var isGranted: Bool {
    switch self {
    case .fullDiskAccess:
      !ChromiumBrowser.allCases.contains { browser in
        guard case .failure(let error) = LocalState.profiles(at: browser.localState) else {
          return false
        }
        return LocalStateFailure(error) == .needsFullDiskAccess
      }
    case .accessibility: AXIsProcessTrusted()
    }
  }
}

/// The panel beside System Settings that holds a tile the person drags into a permission's list,
/// in place of finding Switchboard with +. One shows at a time; it closes itself on the grant,
/// after 5 minutes, or on Close.
@MainActor
final class PermissionHelper: NSObject {
  private static let settingsBundleID = "com.apple.systempreferences"
  private static var current: PermissionHelper?

  static func open(_ permission: Permission) {
    current?.close()
    NSWorkspace.shared.open(permission.settingsURL)
    current = PermissionHelper(permission)
  }

  /// 24 pt right of the window, else left, else centred over its lower edge; always inside
  /// `visible`. All rectangles in AppKit's bottom-left screen coordinates.
  nonisolated static func panelFrame(size: CGSize, beside window: CGRect, within visible: CGRect)
    -> CGRect
  {
    let gap = 24.0
    var origin =
      if window.maxX + gap + size.width <= visible.maxX {
        CGPoint(x: window.maxX + gap, y: window.midY - size.height / 2)
      } else if window.minX - gap - size.width >= visible.minX {
        CGPoint(x: window.minX - gap - size.width, y: window.midY - size.height / 2)
      } else {
        CGPoint(x: window.midX - size.width / 2, y: window.minY - size.height / 2)
      }
    origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
    origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
    return CGRect(origin: origin, size: size)
  }

  /// The screen holding most of the window, so a window dragged half off one still has a helper;
  /// nil when it is on none.
  nonisolated static func screenFrame(for window: CGRect, among screens: [CGRect]) -> CGRect? {
    let area = { (screen: CGRect) in
      let overlap = screen.intersection(window)
      return overlap.width * overlap.height
    }
    return screens.filter { area($0) > 0 }.max { area($0) < area($1) }
  }

  private let permission: Permission
  private let panel = NSPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: true)
  private let dim = NSWindow(
    contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
  private let cutout = CutoutView()
  private let title = NSTextField(labelWithString: "")
  private let subtitle = NSTextField(labelWithString: "")
  private let tile = DragTile()
  private var settingsFrame = CGRect.null
  private var tasks: [Task<Void, Never>] = []

  private init(_ permission: Permission) {
    self.permission = permission
    super.init()

    title.font = .systemFont(ofSize: 14, weight: .semibold)
    title.textColor = NSColor(resource: .neutralText)
    subtitle.font = .systemFont(ofSize: 12)
    subtitle.textColor = NSColor(resource: .onSurfaceVariant)
    let closeButton = NSButton(
      image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")!, target: self,
      action: #selector(close))
    closeButton.isBordered = false
    closeButton.contentTintColor = NSColor(resource: .onSurfaceVariant)
    closeButton.toolTip = "Close"
    closeButton.widthAnchor.constraint(equalToConstant: 32).isActive = true
    closeButton.heightAnchor.constraint(equalToConstant: 32).isActive = true

    let text = NSStackView(views: [title, subtitle])
    text.orientation = .vertical
    text.alignment = .leading
    text.spacing = 4
    let header = NSStackView(views: [text])
    header.addView(closeButton, in: .trailing)
    header.alignment = .top
    let content = NSStackView(views: [header, tile])
    content.orientation = .vertical
    content.spacing = 12
    content.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
    NSLayoutConstraint.activate([
      content.widthAnchor.constraint(equalToConstant: 352),
      header.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -32),
      tile.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -32),
    ])
    let size = content.fittingSize

    let background = NSBox()
    background.boxType = .custom
    background.titlePosition = .noTitle
    background.fillColor = NSColor(resource: .neutralBg)
    background.borderColor = NSColor(resource: .outlineVariant)
    background.borderWidth = 1
    background.cornerRadius = 12
    background.contentViewMargins = .zero
    background.contentView = content
    panel.contentView = background
    panel.setContentSize(size)
    panel.hidesOnDeactivate = false
    panel.level = .floating
    panel.isOpaque = false
    panel.backgroundColor = .clear

    dim.contentView = cutout
    dim.ignoresMouseEvents = true
    dim.level = .floating
    dim.isOpaque = false
    dim.backgroundColor = .clear
    dim.hasShadow = false

    show(dragging: false)
    tile.onDragStart = { [unowned self] in show(dragging: true) }
    // A drop the list took keeps the confirm copy up while macOS asks for Touch ID.
    tile.onDragEnd = { [unowned self] point, operation in
      tile.alphaValue = 1
      if !settingsFrame.contains(point) || operation.isEmpty { show(dragging: false) }
    }

    tasks = [
      Task {
        // Another app's window sends no move events, so its frame is polled. A sleep that ended
        // just before close() still returns normally, and a follow() then would show the closed
        // helper again, so cancellation is checked after it too.
        while (try? await Task.sleep(for: .seconds(0.15))) != nil, !Task.isCancelled { follow() }
      },
      Task {
        // A deadline, not a count of sleeps: under load each sleep ran long, and 300 of them kept
        // the helper up for over half an hour.
        let deadline = ContinuousClock.now + .seconds(300)
        while ContinuousClock.now < deadline {
          guard (try? await Task.sleep(for: .seconds(1))) != nil, !Task.isCancelled else { return }
          if permission.isGranted {
            // The cooperative activate() is refused while System Settings is frontmost (tried on
            // macOS 27.2, as was NSRunningApplication.activate); only this deprecated call works.
            NSApp.activate(ignoringOtherApps: true)
            break
          }
        }
        close()
      },
    ]
  }

  private func show(dragging: Bool) {
    (title.stringValue, subtitle.stringValue) = permission.helperCopy(dragging: dragging)
    tile.alphaValue = dragging ? 0.5 : 1
  }

  private func follow() {
    guard
      NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.settingsBundleID,
      let window = Self.settingsWindow(),
      let frame = Self.screenFrame(for: window, among: NSScreen.screens.map(\.frame)),
      let screen = NSScreen.screens.first(where: { $0.frame == frame })
    else {
      panel.orderOut(nil)
      dim.orderOut(nil)
      return
    }
    settingsFrame = window
    dim.setFrame(screen.frame, display: false)
    cutout.cutout = window.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
    panel.setFrame(
      Self.panelFrame(size: panel.frame.size, beside: window, within: screen.visibleFrame),
      display: false)
    if !panel.isVisible {
      dim.orderFrontRegardless()
      panel.orderFrontRegardless()
    }
  }

  /// System Settings' largest normal window, in AppKit screen coordinates. Window bounds need no
  /// Screen Recording grant; titles would.
  private static func settingsWindow() -> CGRect? {
    guard
      let pid = NSRunningApplication.runningApplications(withBundleIdentifier: settingsBundleID)
        .first?.processIdentifier,
      let windows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]],
      let primary = NSScreen.screens.first
    else { return nil }
    return
      windows
      .compactMap { info -> CGRect? in
        guard
          info[kCGWindowOwnerPID as String] as? pid_t == pid,
          info[kCGWindowLayer as String] as? Int == 0,
          let bounds = info[kCGWindowBounds as String] as? NSDictionary,
          let rect = CGRect(dictionaryRepresentation: bounds),
          rect.width >= 320, rect.height >= 240
        else { return nil }
        // CG measures from the primary screen's top-left corner, AppKit from its bottom-left.
        return CGRect(
          x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
      }
      .max { $0.width * $0.height < $1.width * $1.height }
  }

  @objc private func close() {
    for task in tasks { task.cancel() }
    panel.orderOut(nil)
    dim.orderOut(nil)
    Self.current = nil
  }
}

/// Dims the screen except a rounded hole over System Settings, so its list stays the focus. The
/// window ignores the mouse, so the drop lands on the list beneath.
private final class CutoutView: NSView {
  var cutout = CGRect.zero {
    didSet { if cutout != oldValue { needsDisplay = true } }
  }

  override func draw(_ dirtyRect: NSRect) {
    let path = NSBezierPath(rect: bounds)
    path.append(NSBezierPath(roundedRect: cutout, xRadius: 12, yRadius: 12))
    path.windingRule = .evenOdd
    NSColor.black.withAlphaComponent(0.4).setFill()
    path.fill()
  }
}

/// Switchboard's icon and name, dragged as the app bundle's file URL: what System Settings' lists
/// take from + too.
private final class DragTile: NSStackView, NSDraggingSource {
  var onDragStart: () -> Void = {}
  var onDragEnd: (NSPoint, NSDragOperation) -> Void = { _, _ in }
  private let icon = NSImageView(image: NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))

  init() {
    super.init(frame: .zero)
    let name = NSTextField(labelWithString: AppInfo.name)
    name.font = .systemFont(ofSize: 14, weight: .semibold)
    name.textColor = NSColor(resource: .neutralText)
    let grip = NSImageView(
      image: NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: nil)!)
    grip.contentTintColor = NSColor(resource: .onSurfaceVariant)
    icon.widthAnchor.constraint(equalToConstant: 40).isActive = true
    icon.heightAnchor.constraint(equalToConstant: 40).isActive = true
    addView(icon, in: .leading)
    addView(name, in: .leading)
    addView(grip, in: .trailing)
    spacing = 12
    edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
    toolTip = "Drag Switchboard into System Settings"
    setAccessibilityElement(true)
    setAccessibilityRole(.group)
    setAccessibilityLabel("Drag Switchboard into System Settings")
  }

  required init?(coder: NSCoder) { fatalError("not used from a nib") }

  override func draw(_ dirtyRect: NSRect) {
    let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
    NSColor(resource: .surfaceContainerLowest).setFill()
    border.fill()
    border.setLineDash([4, 3], count: 2, phase: 0)
    NSColor(resource: .onSurfaceVariant).setStroke()
    border.stroke()
  }

  // One press starts the drag although Switchboard isn't the active app.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  // The icon and name would otherwise take the press.
  override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }

  override func mouseDown(with event: NSEvent) {}

  override func mouseDragged(with event: NSEvent) {
    let item = NSDraggingItem(pasteboardWriter: Bundle.main.bundleURL as NSURL)
    item.setDraggingFrame(icon.convert(icon.bounds, to: self), contents: icon.image)
    beginDraggingSession(with: [item], event: event, source: self)
    onDragStart()
  }

  // Copy only: a stray drop in Finder must never move the app bundle.
  func draggingSession(
    _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
  ) -> NSDragOperation { .copy }

  func draggingSession(
    _ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation
  ) { onDragEnd(screenPoint, operation) }
}
