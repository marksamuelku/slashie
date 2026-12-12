import AppKit
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "launcher")

/// What opening a workspace does, worked out before anything launches.
struct LaunchPlan {
  var apps: [AppLaunch] = []
  var tabs: TabLaunch?
  /// Items that won't open, each with the message shown on it.
  var failures: [Item.ID: String] = [:]

  struct AppLaunch: Equatable {
    let item: Item.ID
    let name: String
    let app: URL
    let opens: [URL]
  }

  enum TabLaunch: Equatable {
    case chromium(ChromiumBrowser, arguments: [String], items: [Item.ID])
    case safari(urls: [URL], items: [Item.ID])

    var items: [Item.ID] {
      switch self {
      case .chromium(_, _, let items), .safari(_, let items): items
      }
    }
  }

  /// `browsers` is what `ChromiumBrowser.detectInstalled()` found: the profile is checked
  /// against it because a Chromium browser silently creates a profile directory it doesn't have.
  /// `installed` tells a missing browser from one never opened, which detection leaves out too.
  init(
    _ workspace: Workspace, installed: Set<ChromiumBrowser>, browsers: [DetectedBrowser]
  ) {
    for (item, app) in workspace.apps where item.isEnabled {
      if FileManager.default.fileExists(atPath: app.url.path) {
        apps.append(AppLaunch(item: item.id, name: app.name, app: app.url, opens: app.opens))
      } else {
        failures[item.id] =
          "\(app.name) wasn’t found at \((app.url.path as NSString).abbreviatingWithTildeInPath)."
      }
    }

    let tabs = workspace.tabs.filter(\.item.isEnabled)
    guard !tabs.isEmpty else { return }
    let items = tabs.map(\.item.id)
    let urls = tabs.map(\.tab.url)
    switch workspace.browserProfile {
    case nil:
      fail(items, "Choose a browser profile in the inspector to open tabs.")
    case .safari:
      self.tabs = .safari(urls: urls, items: items)
    case .chromium(let browser, let directory):
      guard installed.contains(browser) else {
        fail(items, "\(browser.rawValue) isn’t installed.")
        return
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
        return
      }
      guard profiles.contains(where: { $0.directory == directory }) else {
        fail(items, "The \(browser.rawValue) profile “\(directory)” no longer exists.")
        return
      }
      // --new-window: without it a running browser adds the tabs to the profile's open window.
      self.tabs = .chromium(
        browser,
        arguments: ["--profile-directory=\(directory)", "--new-window"]
          + urls.map(\.absoluteString),
        items: items)
    }
  }

  private mutating func fail(_ items: [Item.ID], _ message: String) {
    for item in items { failures[item] = message }
  }
}

extension LaunchPlan {
  /// Starts everything at once and returns. `failed` gets each item that doesn't open: the
  /// planned failures right away, the rest as macOS reports them.
  @MainActor func run(failed: @escaping @MainActor (Item.ID, String) -> Void) {
    for (item, message) in failures { failed(item, message) }
    for app in apps {
      Task {
        guard let message = await Self.open(app) else { return }
        log.error("\(message, privacy: .public)")
        failed(app.item, message)
      }
    }
    if let tabs {
      Task {
        guard let message = await Self.open(tabs) else { return }
        log.error("\(message, privacy: .public)")
        for item in tabs.items { failed(item, message) }
      }
    }
  }

  /// A running app is brought forward and handed its documents, not launched again.
  @MainActor private static func open(_ app: AppLaunch) async -> String? {
    do {
      if app.opens.isEmpty {
        try await NSWorkspace.shared.openApplication(at: app.app, configuration: .init())
      } else {
        try await NSWorkspace.shared.open(
          app.opens, withApplicationAt: app.app, configuration: .init())
      }
      return nil
    } catch {
      return "\(app.name) couldn’t open: \(error.localizedDescription)"
    }
  }

  @MainActor private static func open(_ tabs: TabLaunch) async -> String? {
    switch tabs {
    case .chromium(let browser, let arguments, _):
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
    case .safari(let urls, _):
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
