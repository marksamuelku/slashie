import AppKit

/// A connected display, in the top-left, y-down points Accessibility uses.
struct Display: Hashable {
  /// From `CGDisplayCreateUUIDFromDisplayID`, as a `TargetDisplay` stores it.
  var id: UUID
  var name: String
  var frame: CGRect
  /// The frame without the menu bar and the Dock.
  var visibleFrame: CGRect
}

extension Display {
  /// The main display first. AppKit lists the primary screen, the one holding the menu bar's
  /// origin, first; `NSScreen.main` would follow the key window instead.
  @MainActor static func connected() -> [Display] {
    guard let primary = NSScreen.screens.first else { return [] }
    return NSScreen.screens.compactMap { screen in
      guard
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
          as? CGDirectDisplayID,
        let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue(),
        let id = UUID(uuidString: CFUUIDCreateString(nil, uuid) as String)
      else { return nil }
      return Display(
        id: id, name: screen.localizedName,
        frame: WindowLayout.flipped(screen.frame, primaryHeight: primary.frame.height),
        visibleFrame: WindowLayout.flipped(
          screen.visibleFrame, primaryHeight: primary.frame.height))
    }
  }

  /// The target display picker's choices after "Any Display": each connected display, with " 1"
  /// and " 2" after a name two of them share, then `target` with " (Not Connected)" when it
  /// isn't connected. Each choice saves the display's own name, never the number.
  static func pickerChoices(target: TargetDisplay?, connected: [Display]) -> [(
    display: TargetDisplay, label: String
  )] {
    var choices = connected.map { display in
      let namesakes = connected.filter { $0.name == display.name }
      return (
        display: TargetDisplay(id: display.id, name: display.name),
        label: namesakes.count > 1
          ? "\(display.name) \(namesakes.firstIndex(of: display)! + 1)" : display.name
      )
    }
    if let target, !connected.contains(where: { $0.id == target.id }) {
      choices.append((target, "\(target.name) (Not Connected)"))
    }
    return choices
  }
}

/// An on-screen window, bounds in CG's coordinates (from the primary screen's top-left corner).
struct OnScreenWindow {
  let number: Int
  let pid: pid_t
  let layer: Int
  let bounds: CGRect

  /// Front to back, on every layer. Needs no Screen Recording grant; titles would.
  static func all() -> [OnScreenWindow] {
    let windows =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    return windows.compactMap {
      guard let number = $0[kCGWindowNumber as String] as? Int,
        let pid = $0[kCGWindowOwnerPID as String] as? pid_t,
        let layer = $0[kCGWindowLayer as String] as? Int,
        let bounds = $0[kCGWindowBounds as String] as? NSDictionary,
        let rect = CGRect(dictionaryRepresentation: bounds)
      else { return nil }
      return OnScreenWindow(number: number, pid: pid, layer: layer, bounds: rect)
    }
  }
}

/// Where saved windows go, and reading and moving apps' front windows through Accessibility.
/// Accessibility calls wait on the app they ask, which may still be launching or be hung, so
/// the async ones run off the main actor.
enum WindowLayout {
  /// An AppKit screen rectangle (origin at the primary screen's bottom-left, y up) in
  /// Accessibility's coordinates (origin at its top-left, y down).
  static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
  }

  /// The frame to give a window, or nil to leave it: on the target display, else the saved
  /// display, else the main one, always inside its visible frame. `displays` lists the main
  /// display first; `currentSize` is used only when there is no saved frame.
  static func placement(
    saved: WindowFrame?, currentSize: CGSize, target: TargetDisplay?, displays: [Display]
  ) -> CGRect? {
    guard let main = displays.first else { return nil }
    let connected = { (id: UUID?) in displays.first { $0.id == id } }
    let display = connected(target?.id) ?? connected(saved?.display.id) ?? main
    let visible = display.visibleFrame
    var frame: CGRect
    if let saved {
      // Full size over full size, offset from the full frame: a display of the saved one's size
      // gets the same frame. Step 6 then keeps it off the menu bar and the Dock.
      let scale =
        display.id == saved.display.id
        ? 1
        : min(
          1, display.frame.width / saved.displaySize.width,
          display.frame.height / saved.displaySize.height)
      frame = CGRect(
        x: display.frame.minX + saved.x * scale, y: display.frame.minY + saved.y * scale,
        width: saved.width * scale, height: saved.height * scale)
    } else if target != nil {
      let scale = min(1, visible.width / currentSize.width, visible.height / currentSize.height)
      let size = CGSize(width: currentSize.width * scale, height: currentSize.height * scale)
      frame = CGRect(
        origin: CGPoint(
          x: visible.midX - size.width / 2, y: visible.midY - size.height / 2), size: size)
    } else {
      return nil
    }
    frame.origin.x = max(visible.minX, min(frame.minX, visible.maxX - frame.width))
    frame.origin.y = max(visible.minY, min(frame.minY, visible.maxY - frame.height))
    frame.size.width = min(frame.width, visible.maxX - frame.minX)
    frame.size.height = min(frame.height, visible.maxY - frame.minY)
    return frame
  }

  /// Waits up to 10 s for the app to have a window not in `shown` and places the frontmost
  /// such window, from `saved` or onto `target`. When `shown` is empty, as on a launch, one
  /// showing a file the item doesn't open is placed only when the 10 s run out with no other: a
  /// launched app may reopen windows from its last session. `shown` is empty when the app was handed no
  /// documents or wasn't running, and the app's windows from before the open otherwise. A window
  /// in full screen or minimized is left alone, and so is an app that shows no new window: some
  /// open with none, and a document already open adds none.
  static func place(
    _ saved: WindowFrame?, target: TargetDisplay?, pid: pid_t, shown: Set<AXUIElement>,
    opens: [URL], displays: [Display]
  ) async {
    let app = AXUIElementCreateApplication(pid)
    let read = { (passingOverOtherFiles: Bool) in
      newFront(
        frontWindow(of: pid), windows: attribute(app, kAXWindowsAttribute) ?? [], shown: shown,
        opens: opens, passingOverOtherFiles: passingOverOtherFiles
      ) { attribute($0, kAXDocumentAttribute) }
    }
    let deadline = ContinuousClock.now + .seconds(10)
    var window = read(shown.isEmpty)
    while window == nil, ContinuousClock.now < deadline {
      try? await Task.sleep(for: .milliseconds(200))
      window = read(shown.isEmpty)
    }
    if window != nil, !opens.isEmpty {
      // Several documents open one after another; reading again after a pause takes the one left
      // in front. A document that opens later than the pause is left where it opens.
      try? await Task.sleep(for: .milliseconds(500))
      window = read(shown.isEmpty) ?? window
    }
    guard let window = window ?? read(false) else { return }
    move(window, saved: saved, target: target, displays: displays)
  }

  /// Moves the on-screen window numbered `number` onto `target`, as an app's front window with
  /// no saved frame. No public call maps a window number to its Accessibility window, so this
  /// takes the owner's one window with the same frame; when two share it, nothing moves.
  static func place(windowNumber number: Int, target: TargetDisplay, displays: [Display]) async {
    guard
      let info =
        (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(number))
        as? [[String: Any]])?.first,
      let pid = info[kCGWindowOwnerPID as String] as? pid_t,
      let bounds = info[kCGWindowBounds as String] as? NSDictionary,
      let bounds = CGRect(dictionaryRepresentation: bounds as CFDictionary)
    else { return }
    let windows: [AXUIElement] =
      attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) ?? []
    let matches = windows.filter { frame(of: $0) == bounds }
    guard matches.count == 1 else { return }
    move(matches[0], saved: nil, target: target, displays: displays)
  }

  private static func move(
    _ window: AXUIElement, saved: WindowFrame?, target: TargetDisplay?, displays: [Display]
  ) {
    guard !isFullScreen(window), !isMinimized(window), let current = frame(of: window),
      let placed = placement(
        saved: saved, currentSize: current.size, target: target, displays: displays)
    else { return }
    var origin = placed.origin
    var size = placed.size
    // Two calls, so a fixed-size window that refuses the size still moves.
    AXUIElementSetAttributeValue(
      window, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &origin)!)
    AXUIElementSetAttributeValue(
      window, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
  }

  enum Skip: Equatable {
    case fullScreen
    case minimized
  }

  /// The app's front window. Needs Accessibility: without it every app would read as having no
  /// window. A window on no connected display reads as none.
  static func capturedWindow(pid: pid_t, displays: [Display]) async -> CapturedWindow {
    guard let window = frontWindow(of: pid) else { return .none }
    return capturedWindow(
      title: attribute(window, kAXTitleAttribute) ?? "", fullScreen: isFullScreen(window),
      minimized: isMinimized(window), frame: frame(of: window), displays: displays)
  }

  /// The app's standard windows, front to back. Accessibility lists only the current Space's.
  static func standardWindows(of pid: pid_t) -> [AccessibilityWindow] {
    let windows: [AXUIElement] =
      attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) ?? []
    return windows.compactMap { window in
      guard (attribute(window, kAXSubroleAttribute) as String?) == kAXStandardWindowSubrole,
        let frame = frame(of: window)
      else { return nil }
      return AccessibilityWindow(
        title: attribute(window, kAXTitleAttribute) ?? "", frame: frame,
        isMinimized: isMinimized(window))
    }
  }

  /// The frame is saved on the display holding most of it.
  static func capturedWindow(
    title: String, fullScreen: Bool, minimized: Bool, frame: CGRect?, displays: [Display]
  ) -> CapturedWindow {
    if fullScreen { return .fullScreen(title: title) }
    if minimized { return .minimized(title: title) }
    guard let frame,
      let screen = PermissionHelper.screenFrame(for: frame, among: displays.map(\.frame)),
      let display = displays.first(where: { $0.frame == screen })
    else { return .none }
    return .shown(
      title: title,
      frame: WindowFrame(
        display: TargetDisplay(id: display.id, name: display.name),
        displaySize: .init(width: display.frame.width, height: display.frame.height),
        x: frame.minX - display.frame.minX, y: frame.minY - display.frame.minY,
        width: frame.width, height: frame.height))
  }

  private static func isFullScreen(_ window: AXUIElement) -> Bool {
    attribute(window, "AXFullScreen") == true
  }

  private static func isMinimized(_ window: AXUIElement) -> Bool {
    attribute(window, kAXMinimizedAttribute) == true
  }

  /// Of the windows not in `shown`, `front` first and then `windows`, which Accessibility lists
  /// front to back: the first that shows one of `opens`' files or a file inside one of its
  /// folders, else the first that shows no file. A window showing another file is likely one the
  /// app restored from its last session, so it is taken only when not `passingOverOtherFiles`.
  /// `document` is a window's `AXDocument`, a URL string.
  static func newFront(
    _ front: AXUIElement?, windows: [AXUIElement], shown: Set<AXUIElement>, opens: [URL],
    passingOverOtherFiles: Bool, document: (AXUIElement) -> String?
  ) -> AXUIElement? {
    // Resolved on both sides: an app may name /tmp as /private/tmp.
    let opened = opens.filter(\.isFileURL).map { $0.resolvingSymlinksInPath().path }
    let new = ([front].compactMap(\.self) + windows).filter { !shown.contains($0) }
    // Nil when the window shows no file, or the item opens none: then it can't be told apart.
    let showsOpened = new.map { window -> Bool? in
      guard !opened.isEmpty, let url = document(window).flatMap(URL.init(string:)), url.isFileURL
      else { return nil }
      let path = url.resolvingSymlinksInPath().path
      return opened.contains { path == $0 || path.hasPrefix($0 + "/") }
    }
    let ranked = zip(new, showsOpened)
    return ranked.first { $0.1 == true }?.0 ?? ranked.first { $0.1 == nil }?.0
      ?? (passingOverOtherFiles ? nil : new.first)
  }

  static func windows(of pid: pid_t) async -> Set<AXUIElement> {
    Set(attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) ?? [])
  }

  /// The main window, else the focused window, else the first.
  private static func frontWindow(of pid: pid_t) -> AXUIElement? {
    let app = AXUIElementCreateApplication(pid)
    if let window: AXUIElement = attribute(app, kAXMainWindowAttribute)
      ?? attribute(app, kAXFocusedWindowAttribute)
    {
      return window
    }
    let windows: [AXUIElement]? = attribute(app, kAXWindowsAttribute)
    return windows?.first
  }

  private static func frame(of window: AXUIElement) -> CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard let position: AXValue = attribute(window, kAXPositionAttribute),
      let extent: AXValue = attribute(window, kAXSizeAttribute),
      AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(extent, .cgSize, &size)
    else { return nil }
    return CGRect(origin: origin, size: size)
  }

  static func attribute<Value>(_ element: AXUIElement, _ name: String) -> Value? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
      return nil
    }
    return value as? Value
  }
}
