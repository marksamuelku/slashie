import AppKit

/// What opening a whole workspace does to the apps and browser profile windows of every other
/// workspace (`docs/specs/switch-behavior.md`).
enum SwitchBehavior: String, Codable, CaseIterable {
  case keep, hide, quit

  var title: String {
    switch self {
    case .keep: "Keep Others Open"
    case .hide: "Hide Others"
    case .quit: "Quit Others"
    }
  }

  struct RunningApp: Equatable {
    let bundleIdentifier: String
    let processIdentifier: pid_t
  }

  /// The running apps that opening workspace `opening` hides or quits: those an enabled item of
  /// another workspace names, unless the opening workspace lists them too (on or off), they are a
  /// browser (handled per profile window instead) or Slashie itself. Finder is hidden but never
  /// quit, since it only relaunches. Without Accessibility nothing is hidden.
  /// `bundleIdentifier` reads an item's bundle; nil (the bundle is gone) skips the item.
  func apps(
    opening: Workspace.ID, among workspaces: [Workspace], running: [RunningApp],
    isAccessibilityGranted: Bool, ownBundleIdentifier: String?,
    bundleIdentifier: (URL) -> String?
  ) -> [pid_t] {
    guard self == .quit || (self == .hide && isAccessibilityGranted) else { return [] }
    func identifiers(_ apps: [(item: Item, app: AppItem)]) -> Set<String> {
      Set(apps.compactMap { bundleIdentifier($0.app.url) })
    }
    let others = identifiers(
      workspaces.filter { $0.id != opening }.flatMap(\.apps).filter(\.item.isEnabled))
    let touched = others.subtracting(
      identifiers(workspaces.filter { $0.id == opening }.flatMap(\.apps))
        .union(ChromiumBrowser.allCases.map(\.bundleIdentifier))
        .union([BrowserTarget.safariBundleIdentifier])
        .union([ownBundleIdentifier].compactMap(\.self))
        .union(self == .quit ? ["com.apple.finder"] : []))
    return running.filter { touched.contains($0.bundleIdentifier) }.map(\.processIdentifier)
  }

  /// The browser profiles whose windows opening workspace `opening` minimizes (hide) or closes
  /// (quit): every other workspace's, minus its own and those of a browser it lists as an app (on
  /// or off), whose windows it keeps as it keeps any app it lists. None without Accessibility,
  /// which finding the windows needs. `bundleIdentifier` reads an item's bundle.
  func profiles(
    opening: Workspace.ID, among workspaces: [Workspace], isAccessibilityGranted: Bool,
    bundleIdentifier: (URL) -> String?
  ) -> Set<BrowserTarget> {
    guard self != .keep, isAccessibilityGranted else { return [] }
    let own = workspaces.filter { $0.id == opening }
    let listed = Set(own.flatMap(\.apps).compactMap { bundleIdentifier($0.app.url) })
    return Set(workspaces.filter { $0.id != opening }.compactMap(\.browserProfile))
      .subtracting(own.compactMap(\.browserProfile))
      .filter { !listed.contains($0.bundleIdentifier) }
  }

  /// The profile a window belongs to: Safari's one profile; for a Chromium browser, its only
  /// profile when the title ends with " - <browser>", else the one whose display name follows
  /// " - <browser> - " at the end of the title (record 0007). Nil for a private or Guest window
  /// (Incognito, Guest, InPrivate, Safari Private), marked at the end of its title, which no
  /// workspace opened and whose tabs can't be reopened; for an installed web app's window, whose
  /// title lacks the browser's name and which people treat as its own app; and when the owner
  /// can't be told: a name two profiles share, a browser whose profiles couldn't be read, or an
  /// app that isn't a browser.
  static func owner(
    ofWindowTitled title: String, browserBundleIdentifier: String, browsers: [DetectedBrowser]
  ) -> BrowserTarget? {
    // English only: in another UI language a private window still counts as its profile's; match
    // the localized strings if that matters. Chrome's marks are Chromium's accessible window titles;
    // Edge's " (InPrivate)" was checked (record 0010), its " (Guest)" wasn't; Brave's and Safari's
    // are unverified (the spec's manual checklist). Safari's title is the bare page title, so only
    // Safari's own mark counts there.
    if browserBundleIdentifier == BrowserTarget.safariBundleIdentifier {
      return title.hasSuffix(", Private Browsing") ? nil : .safari
    }
    guard !isPrivate(chromiumWindowTitled: title) else { return nil }
    guard
      let detected = browsers.first(where: {
        $0.browser.bundleIdentifier == browserBundleIdentifier
      }),
      case .success(let profiles) = detected.profiles
    else { return nil }
    let ending = " - \(detected.browser.rawValue)"
    let owners =
      profiles.count == 1
      ? profiles.filter { _ in title.hasSuffix(ending) }
      : profiles.filter { title.hasSuffix("\(ending) - \($0.name)") }
    guard owners.count == 1 else { return nil }
    return .chromium(detected.browser, profileDirectory: owners[0].directory)
  }

  /// Whether a Chromium window's title ends in a private or Guest mark.
  static func isPrivate(chromiumWindowTitled title: String) -> Bool {
    [" (Incognito)", " (Guest)", " (InPrivate)", " (Private)"].contains { title.hasSuffix($0) }
  }

  /// Hides or quits the apps of every workspace but `kept`, and minimizes or closes their profile
  /// windows. `browsers` is what `ChromiumBrowser.detectInstalled()` found.
  @MainActor func leaveOthers(
    keeping kept: Workspace.ID, among workspaces: [Workspace], browsers: [DetectedBrowser]
  ) {
    let running = NSWorkspace.shared.runningApplications
    // Read now, not the hub's cached grant: a hotkey opens a workspace with Slashie in the
    // background.
    let isAccessibilityGranted = Permission.accessibility.isGranted
    let touched = apps(
      opening: kept, among: workspaces,
      running: running.compactMap { app in
        app.bundleIdentifier.map {
          RunningApp(bundleIdentifier: $0, processIdentifier: app.processIdentifier)
        }
      },
      isAccessibilityGranted: isAccessibilityGranted,
      ownBundleIdentifier: Bundle.main.bundleIdentifier,
      bundleIdentifier: { Bundle(url: $0)?.bundleIdentifier })
    for app in running where touched.contains(app.processIdentifier) {
      // A normal quit, as the Dock's: an app with unsaved work asks, and Slashie doesn't wait.
      _ = self == .hide ? app.hide() : app.terminate()
    }
    let profiles = profiles(
      opening: kept, among: workspaces, isAccessibilityGranted: isAccessibilityGranted,
      bundleIdentifier: { Bundle(url: $0)?.bundleIdentifier })
    if !profiles.isEmpty {
      handleWindows(of: running, profiles: profiles, browsers: browsers)
    }
  }

  /// Minimizes (hide) or closes (quit) the windows of the running browsers that belong to
  /// `profiles`. Closing presses the window's close button, so a browser's own "close all tabs?"
  /// prompt still asks.
  @MainActor func handleWindows(
    of running: [NSRunningApplication], profiles: Set<BrowserTarget>, browsers: [DetectedBrowser]
  ) {
    let browserIdentifiers = Set(
      browsers.map(\.browser.bundleIdentifier) + [BrowserTarget.safariBundleIdentifier])
    for app in running {
      guard let identifier = app.bundleIdentifier, browserIdentifiers.contains(identifier),
        let windows: [AXUIElement] = WindowLayout.attribute(
          AXUIElementCreateApplication(app.processIdentifier), kAXWindowsAttribute)
      else { continue }
      for window in windows {
        guard let title: String = WindowLayout.attribute(window, kAXTitleAttribute),
          let owner = Self.owner(
            ofWindowTitled: title, browserBundleIdentifier: identifier, browsers: browsers),
          profiles.contains(owner)
        else { continue }
        if self == .hide {
          AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        } else if let button: AXUIElement = WindowLayout.attribute(window, kAXCloseButtonAttribute)
        {
          AXUIElementPerformAction(button, kAXPressAction as CFString)
        }
      }
    }
  }
}
