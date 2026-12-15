import AppKit
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "launcher")

/// What opening a workspace or some of its launch groups does, worked out before anything
/// launches.
struct LaunchPlan {
  var apps: [AppLaunch] = []
  /// One per group with enabled tabs, in group order.
  var tabs: [TabLaunch] = []
  /// Items that won't open, each with the message shown on it.
  var failures: [Item.ID: String] = [:]

  struct AppLaunch: Equatable {
    let item: Item.ID
    let name: String
    let app: URL
    let opens: [URL]
    let frame: WindowFrame?
    /// The group's target display.
    let display: TargetDisplay?
  }

  enum TabLaunch: Equatable {
    case chromium(
      ChromiumBrowser, arguments: [String], items: [Item.ID], display: TargetDisplay?)
    case safari(urls: [URL], items: [Item.ID], display: TargetDisplay?)

    var items: [Item.ID] {
      switch self {
      case .chromium(_, _, let items, _), .safari(_, let items, _): items
      }
    }

    /// The group's target display.
    var display: TargetDisplay? {
      switch self {
      case .chromium(_, _, _, let display), .safari(_, _, let display): display
      }
    }
  }

  /// `browsers` is what `ChromiumBrowser.detectInstalled()` found: the profile is checked
  /// against it because a Chromium browser silently creates a profile directory it doesn't have.
  /// `installed` tells a missing browser from one never opened, which detection leaves out too.
  init(
    _ groups: [LaunchGroup], browserProfile: BrowserTarget?, installed: Set<ChromiumBrowser>,
    browsers: [DetectedBrowser]
  ) {
    for group in groups {
      for (item, app) in group.apps where item.isEnabled {
        if FileManager.default.fileExists(atPath: app.url.path) {
          apps.append(
            AppLaunch(
              item: item.id, name: app.name, app: app.url, opens: app.opens, frame: app.frame,
              display: group.display))
        } else {
          failures[item.id] =
            "\(app.name) wasn’t found at \((app.url.path as NSString).abbreviatingWithTildeInPath)."
        }
      }
    }

    for group in groups {
      let tabs = group.tabs.filter(\.item.isEnabled)
      guard !tabs.isEmpty else { continue }
      let items = tabs.map(\.item.id)
      let urls = tabs.map(\.tab.url)
      switch browserProfile {
      case nil:
        fail(items, "Choose a browser profile in the workspace’s editor to open tabs.")
      case .safari:
        self.tabs.append(.safari(urls: urls, items: items, display: group.display))
      case .chromium(let browser, let directory):
        guard installed.contains(browser) else {
          fail(items, "\(browser.rawValue) isn’t installed.")
          continue
        }
        // A browser never opened has no Local State, so no profiles.
        guard
          case .success(let profiles) = browsers.first(where: { $0.browser == browser })?.profiles
            ?? .success([])
        else {
          fail(
            items,
            "Couldn’t check that the \(browser.rawValue) profile still exists. Settings › Browser Profiles says why."
          )
          continue
        }
        guard profiles.contains(where: { $0.directory == directory }) else {
          fail(items, "The \(browser.rawValue) profile “\(directory)” no longer exists.")
          continue
        }
        // --new-window: without it a running browser adds the tabs to the profile's open window.
        self.tabs.append(
          .chromium(
            browser,
            arguments: ["--profile-directory=\(directory)", "--new-window"]
              + urls.map(\.absoluteString),
            items: items, display: group.display))
      }
    }
  }

  private mutating func fail(_ items: [Item.ID], _ message: String) {
    for item in items { failures[item] = message }
  }
}

extension LaunchPlan {
  /// Starts the apps at once and the tab windows one after another, and returns. `failed` gets
  /// each item that doesn't open: the planned failures right away, the rest as macOS reports them.
  /// A group's tabs window goes to its target display. Without Accessibility no window is placed,
  /// and nothing says so here: the editor does.
  @MainActor func run(failed: @escaping @MainActor (Item.ID, String) -> Void) {
    for (item, message) in failures { failed(item, message) }
    let displays = Display.connected()
    let canPlace = Permission.accessibility.isGranted
    for app in apps {
      Task {
        let placing = canPlace && (app.frame != nil || app.display != nil)
        // A running app opens the documents in a new window, so the window to place is one it
        // didn't have before. By resolved path: a saved bundle URL ends in a slash.
        let shown: Set<AXUIElement> =
          if !placing || app.opens.isEmpty {
            []
          } else if let pid = NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleURL?.resolvingSymlinksInPath().path == app.app.resolvingSymlinksInPath().path
          })?.processIdentifier {
            await WindowLayout.windows(of: pid)
          } else {
            []
          }
        // A running app is brought forward and handed its documents, not launched again.
        let running: NSRunningApplication
        do {
          running =
            app.opens.isEmpty
            ? try await NSWorkspace.shared.openApplication(at: app.app, configuration: .init())
            : try await NSWorkspace.shared.open(
              app.opens, withApplicationAt: app.app, configuration: .init())
        } catch {
          let message = "\(app.name) couldn’t open: \(error.localizedDescription)"
          log.error("\(message, privacy: .public)")
          return failed(app.item, message)
        }
        guard placing else { return }
        await WindowLayout.place(
          app.frame, target: app.display, pid: running.processIdentifier, shown: shown,
          opens: app.opens, displays: displays)
      }
    }
    Task {
      for (index, launch) in tabs.enumerated() {
        let browser =
          switch launch {
          case .chromium(let browser, _, _, _): browser.bundleIdentifier
          case .safari: BrowserTarget.safariBundleIdentifier
          }
        let shown = Self.windows(of: browser)
        if let message = await Self.open(launch) {
          log.error("\(message, privacy: .public)")
          for item in launch.items { failed(item, message) }
          continue
        }
        let target = canPlace ? launch.display : nil
        guard index < tabs.count - 1 || target != nil else { break }
        // A Chromium launch returns once its helper instance starts, before the browser draws
        // the window; overlapping launches were never checked to give one window each, and
        // waiting is also what tells this group's window from the next one's. A launch that adds
        // no window holds the next one for the full 10 s.
        let deadline = ContinuousClock.now + .seconds(10)
        var now = Self.windows(of: browser)
        while now.isSubset(of: shown), ContinuousClock.now < deadline {
          try? await Task.sleep(for: .milliseconds(100))
          now = Self.windows(of: browser)
        }
        guard let target, !now.isSubset(of: shown) else { continue }
        // A browser restoring its last session can show its windows one by one; reading the list
        // again after a pause counts them as several, so nothing moves. A restore spread over
        // more than the pause still passes as one window.
        try? await Task.sleep(for: .milliseconds(500))
        guard let window = Self.newWindow(shown: shown, now: Self.windows(of: browser)) else {
          continue
        }
        await WindowLayout.place(windowNumber: window, target: target, displays: displays)
      }
    }
  }

  /// The one window in `now` that isn't in `shown`. Nil when there are none, or several (a
  /// browser restoring its last session): then which one is the group's can't be told.
  static func newWindow(shown: Set<Int>, now: Set<Int>) -> Int? {
    let added = now.subtracting(shown)
    return added.count == 1 ? added.first : nil
  }

  /// The numbers of the browser's on-screen normal windows, across all its processes. Reading
  /// them needs no Screen Recording grant; titles would.
  private static func windows(of bundleIdentifier: String) -> Set<Int> {
    let pids = Set(
      NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        .map(\.processIdentifier))
    let windows =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    return Set(
      windows.compactMap {
        guard let pid = $0[kCGWindowOwnerPID as String] as? pid_t, pids.contains(pid),
          $0[kCGWindowLayer as String] as? Int == 0
        else { return nil }
        return $0[kCGWindowNumber as String] as? Int
      })
  }

  @MainActor private static func open(_ tabs: TabLaunch) async -> String? {
    switch tabs {
    case .chromium(let browser, let arguments, _, _):
      guard
        let url = NSWorkspace.shared.urlForApplication(
          withBundleIdentifier: browser.bundleIdentifier)
      else { return "\(browser.rawValue) isn’t installed." }
      // A new instance is the only way to pass arguments to a running browser: it hands them
      // to the running one and quits.
      let configuration = NSWorkspace.OpenConfiguration()
      configuration.createsNewApplicationInstance = true
      configuration.arguments = arguments
      do {
        try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        return nil
      } catch {
        return "\(browser.rawValue) couldn’t open: \(error.localizedDescription)"
      }
    case .safari(let urls, _, _):
      return openInSafari(urls)
    }
  }

  /// Safari takes no arguments, and URLs opened in it the plain way join its front window, so a
  /// new window needs Apple Events. `NSAppleScript` is main-thread only, so the hub waits while
  /// Safari launches or macOS asks for Automation.
  @MainActor private static func openInSafari(_ urls: [URL]) -> String? {
    let quoted = urls.map {
      "\"" + $0.absoluteString.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    }
    let source = """
      tell application id "\(BrowserTarget.safariBundleIdentifier)"
        make new document with properties {URL:\(quoted[0])}
        tell front window
      \(quoted.dropFirst().map { "    make new tab with properties {URL:\($0)}" }.joined(separator: "\n"))
        end tell
        activate
      end tell
      """
    var error: NSDictionary?
    NSAppleScript(source: source)?.executeAndReturnError(&error)
    guard let error else { return nil }
    if error[NSAppleScript.errorNumber] as? Int == -1743 {
      return
        "Slashie isn’t allowed to control Safari. Turn it on in System Settings › Privacy & Security › Automation."
    }
    return "Safari couldn’t open the tabs: \(error[NSAppleScript.errorMessage] ?? "unknown error")."
  }
}
