import AppKit
import ScriptingBridge

// Capture's Tabs section: which Chromium profile each open window belongs to, and its tabs. A
// window's tabs come from the browser's AppleScript and its profile from its Accessibility title,
// so the two window lists are joined (`docs/specs/capture-session.md`, record 0010).

/// A tab as the browser reported it.
struct CapturedTab: Hashable {
  var title: String
  /// As the browser shows it; only one `TabItem.validatedURL` accepts can be saved.
  var address: String

  /// The row's title: as saving would title it, the host for an untitled page; the address for
  /// an untitled tab Add Tab would refuse.
  var displayTitle: String {
    if let url = TabItem.validatedURL(address) { return TabItem.validatedTitle(title, for: url) }
    return title.oneLine.isEmpty ? address : title.oneLine
  }
}

/// A browser window as its AppleScript reads it, front to back.
struct ScriptWindow: Hashable {
  /// In the top-left, y-down points Accessibility uses.
  var bounds: CGRect
  var isMinimized: Bool
  /// AppleScript `mode` `incognito`: Incognito, InPrivate and Chrome's Guest.
  var isPrivate: Bool
  var activeTabTitle: String
  var tabs: [CapturedTab]
}

/// A browser window as Accessibility reads it, front to back.
struct AccessibilityWindow: Hashable {
  var title: String
  var frame: CGRect
  var isMinimized: Bool
}

enum TabJoin {
  /// What Chromium adds to a window title after the active tab's title for the tab's alert state
  /// (`$1 - Audio playing`), read from Chrome 158's and Edge 159's English `locale.pak`. Only
  /// "Audio playing" was seen in a title (record 0010); English only, as `SwitchBehavior.owner`.
  static let alertMarkers = [
    "Camera and microphone recording", "Microphone recording", "Camera recording",
    "Tab content shared", "Desktop content shared", "Video playing in picture-in-picture mode",
    "Audio playing", "Audio muted", "Bluetooth device connected", "Bluetooth scan active",
    "USB device connected", "HID device connected", "Serial port connected", "Network error",
    "Crashed", "VR presenting to headset",
  ]

  /// The profile directory each of `windows` belongs to, nil to leave its tabs out. Fails closed:
  /// a window that can't be placed in exactly one profile gets nil, never a guessed profile.
  ///
  /// 1. Private windows are dropped from both lists.
  /// 2. A window's candidates are the Accessibility windows with its bounds and minimized state
  ///    whose title, less the browser's ending and an alert marker, is the active tab's title.
  /// 3. Windows with the same key and their candidates pair one to one, by rank in window
  ///    order: when every candidate gives one profile, a window past the last candidate has no
  ///    match; when they span profiles, the two groups must be the same size, else none pairs.
  ///    A candidate whose title gives no profile (a web app window, a shared display name)
  ///    leaves its whole group out.
  /// 4. A window whose active tab has no title is keyed by bounds and minimized state alone,
  ///    after the titled windows, against the candidates they didn't match by title. Its `name`
  ///    would do as the title, but AppleScript cuts long ones short. When a titled window at its
  ///    place found no candidate, its Accessibility window may be among them, so none pairs.
  /// 5. A window with no match is on another Space, in full screen, or its title changed between
  ///    the reads. In a browser of one profile it is that profile's; otherwise it is left out.
  static func profiles(
    of windows: [ScriptWindow], joinedTo accessibility: [AccessibilityWindow],
    browser: ChromiumBrowser, profiles: [BrowserProfile]
  ) -> [String?] {
    let pool = accessibility.filter { !SwitchBehavior.isPrivate(chromiumWindowTitled: $0.title) }
    let owners = pool.map { owner(ofWindowTitled: $0.title, browser: browser, profiles: profiles) }
    let endings =
      profiles.count == 1
      ? [" - \(browser.rawValue)"] : profiles.map { " - \(browser.rawValue) - \($0.name)" }
    func shows(_ title: String, _ tabTitle: String) -> Bool {
      // A title without the browser's ending (a web app window) is compared whole.
      let page =
        endings.first(where: title.hasSuffix).map { title.dropLast($0.count) } ?? title[...]
      return page == tabTitle || alertMarkers.contains { page == "\(tabTitle) - \($0)" }
    }

    var result = [String?](repeating: nil, count: windows.count)
    var unmatched: [Int] = []
    func pair(_ group: [Int], _ candidates: [Int]) {
      guard !candidates.isEmpty else {
        unmatched += group
        return
      }
      let directories = candidates.map { owners[$0] }
      guard !directories.contains(nil) else { return }
      if Set(directories).count == 1 {
        for (rank, index) in group.enumerated() {
          if rank < candidates.count {
            result[index] = directories[0]
          } else {
            unmatched.append(index)
          }
        }
      } else if group.count == candidates.count {
        for (rank, index) in group.enumerated() { result[index] = directories[rank] }
      }
    }

    let shown = windows.indices.filter { !windows[$0].isPrivate }
    let atPlace = { (bounds: CGRect, isMinimized: Bool) in
      pool.indices.filter { pool[$0].frame == bounds && pool[$0].isMinimized == isMinimized }
    }
    var grouped = Set<Int>()
    var matchedByTitle = Set<Int>()
    var unmatchedTitled: [ScriptWindow] = []
    // O(n²) over a browser's windows, fine for the few a person keeps open.
    for index in shown where !windows[index].activeTabTitle.isEmpty && !grouped.contains(index) {
      let window = windows[index]
      let group = shown.filter {
        windows[$0].activeTabTitle == window.activeTabTitle && windows[$0].bounds == window.bounds
          && windows[$0].isMinimized == window.isMinimized
      }
      grouped.formUnion(group)
      let candidates = atPlace(window.bounds, window.isMinimized).filter {
        shows(pool[$0].title, window.activeTabTitle)
      }
      matchedByTitle.formUnion(candidates)
      if candidates.isEmpty { unmatchedTitled.append(window) }
      pair(group, candidates)
    }
    for index in shown where !grouped.contains(index) {
      let window = windows[index]
      let group = shown.filter {
        !grouped.contains($0) && windows[$0].bounds == window.bounds
          && windows[$0].isMinimized == window.isMinimized
      }
      grouped.formUnion(group)
      guard
        !unmatchedTitled.contains(where: {
          $0.bounds == window.bounds && $0.isMinimized == window.isMinimized
        })
      else {
        unmatched += group
        continue
      }
      pair(
        group, atPlace(window.bounds, window.isMinimized).filter { !matchedByTitle.contains($0) })
    }
    if profiles.count == 1 {
      for index in unmatched { result[index] = profiles[0].directory }
    }
    return result
  }

  /// The directory of the profile a window's title names, as `SwitchBehavior.owner` reads it.
  static func owner(
    ofWindowTitled title: String, browser: ChromiumBrowser, profiles: [BrowserProfile]
  ) -> String? {
    guard
      case .chromium(_, let directory) = SwitchBehavior.owner(
        ofWindowTitled: title, browserBundleIdentifier: browser.bundleIdentifier,
        browsers: [DetectedBrowser(browser: browser, profiles: .success(profiles))])
    else { return nil }
    return directory
  }

  /// A process started with its own data folder (an automation browser) has profiles the
  /// default `Local State` doesn't list.
  static func usesDefaultDataFolder(arguments: [String]) -> Bool {
    !arguments.contains { $0.hasPrefix("--user-data-dir") }
  }
}

/// How a tab of the picked profile is listed.
enum TabListing: Equatable {
  /// Add Tab would refuse its address: dimmed and disabled.
  case notWebPage
  /// The workspace already has its URL: unchecked.
  case inWorkspace
  /// An earlier listed tab has its URL: unchecked.
  case repeated
  case new

  /// Each of `tabs` in order, against the workspace saved into, nil for a new one.
  static func listings(_ tabs: [CapturedTab], savingTo workspace: Workspace?) -> [TabListing] {
    var seen = Set<URLComponents?>()
    return tabs.map { tab in
      guard let url = TabItem.validatedURL(tab.address) else { return .notWebPage }
      if workspace?.hasTab(showing: url) == true { return .inWorkspace }
      return seen.insert(url.webPage).inserted ? .new : .repeated
    }
  }
}

/// A Chromium profile with a window open, as the Tabs section's picker lists it.
struct OpenProfile: Hashable {
  let browser: ChromiumBrowser
  let profile: BrowserProfile
  /// Its windows' tabs in window order; nil when Automation of the browser was refused.
  let tabs: [CapturedTab]?

  var target: BrowserTarget { .chromium(browser, profileDirectory: profile.directory) }
}

/// Why a running browser's tabs aren't listed by profile.
enum BrowserNote: Hashable {
  case needsAccessibility(ChromiumBrowser)
  /// It has windows open, and the join placed none of them in a profile.
  case unplacedWindows(ChromiumBrowser)
  case unreadableProfiles(ChromiumBrowser, needsFullDiskAccess: Bool)
  case unreadableTabs(ChromiumBrowser, reason: String)

  var browser: ChromiumBrowser {
    switch self {
    case .needsAccessibility(let browser), .unplacedWindows(let browser),
      .unreadableProfiles(let browser, _), .unreadableTabs(let browser, _):
      browser
    }
  }

  var message: String {
    switch self {
    // The spec's copy for these two doesn't name the browser, so the note starts with it.
    case .needsAccessibility(let browser):
      "\(browser.rawValue): Telling profile windows apart needs Accessibility."
    case .unplacedWindows(let browser):
      "Couldn’t tell which of \(browser.rawValue)’s profiles its open windows belong to."
    case .unreadableProfiles(let browser, needsFullDiskAccess: true):
      "\(browser.rawValue): Slashie needs Full Disk Access to read this browser’s profiles."
    case .unreadableProfiles(let browser, needsFullDiskAccess: false):
      "Couldn’t read \(browser.rawValue)’s profiles."
    case .unreadableTabs(let browser, let reason):
      "Couldn’t read \(browser.rawValue)’s tabs: \(reason)."
    }
  }

  /// The permission its "Open System Settings" button opens, if it has one.
  var permission: Permission? {
    switch self {
    case .needsAccessibility: .accessibility
    case .unreadableProfiles(_, needsFullDiskAccess: true): .fullDiskAccess
    case .unplacedWindows, .unreadableProfiles, .unreadableTabs: nil
    }
  }
}

/// The open Chromium windows' tabs by profile, read when the capture sheet opens or rescans.
struct SessionTabs {
  var profiles: [OpenProfile] = []
  var notes: [BrowserNote] = []
  /// The profile of the frontmost Chromium window that has one.
  var frontmost: BrowserTarget?

  /// The Tabs picker's first choice: the workspace's own profile, which the picker is then fixed
  /// to; else the frontmost window's; else none.
  static func defaultProfile(savingTo workspace: Workspace?, frontmost: BrowserTarget?)
    -> BrowserTarget?
  {
    workspace?.browserProfile ?? frontmost
  }
}

extension BrowserTarget {
  /// "Google Chrome · Acme Work"; the profile's folder name when `browsers` doesn't list it.
  func label(among browsers: [DetectedBrowser]) -> String {
    switch self {
    case .safari: return "Safari · Default"
    case .chromium(let browser, let directory):
      let profiles = browsers.first { $0.browser == browser }.flatMap { try? $0.profiles.get() }
      let name = profiles?.first { $0.directory == directory }?.name ?? directory
      return "\(browser.rawValue) · \(name)"
    }
  }
}

extension SessionTabs {
  /// Reads every running Chromium browser. No Apple Event goes to a browser whose `Local State`
  /// can't be read, that has no window, or whose windows can't be told apart without
  /// Accessibility. The first read of a browser waits on macOS's Automation prompt, so this runs
  /// off the main actor.
  static func read() async -> SessionTabs {
    var session = SessionTabs()
    let isAccessibilityGranted = Permission.accessibility.isGranted
    let onScreen =
      CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]] ?? []
    let onScreenOwners = onScreen.compactMap {
      $0[kCGWindowLayer as String] as? Int == 0 ? $0[kCGWindowOwnerPID as String] as? pid_t : nil
    }
    var frontProfiles: [pid_t: BrowserTarget] = [:]
    for browser in ChromiumBrowser.allCases {
      guard
        let pid = NSRunningApplication.runningApplications(
          withBundleIdentifier: browser.bundleIdentifier
        ).first(where: {
          arguments(of: $0.processIdentifier).map(TabJoin.usesDefaultDataFolder) == true
        })?.processIdentifier
      else { continue }
      let profiles: [BrowserProfile]
      switch LocalState.profiles(at: browser.localState) {
      case .success(let read):
        profiles = read
      case .failure(let error):
        session.notes.append(
          .unreadableProfiles(
            browser, needsFullDiskAccess: LocalStateFailure(error) == .needsFullDiskAccess))
        continue
      case nil:
        session.notes.append(.unreadableProfiles(browser, needsFullDiskAccess: false))
        continue
      }
      // Without Accessibility only a browser of one profile can be read: no title is needed.
      guard isAccessibilityGranted || profiles.count == 1 else {
        session.notes.append(.needsAccessibility(browser))
        continue
      }
      let accessibility = isAccessibilityGranted ? WindowLayout.standardWindows(of: pid) : []
      // Asking a browser with no window would still raise the Automation prompt.
      guard isAccessibilityGranted ? !accessibility.isEmpty : onScreenOwners.contains(pid) else {
        continue
      }
      switch scriptWindows(of: pid) {
      case .read(let windows):
        let owners = TabJoin.profiles(
          of: windows, joinedTo: accessibility, browser: browser, profiles: profiles)
        for profile in profiles {
          let tabs = zip(windows, owners).filter { $1 == profile.directory }.flatMap { $0.0.tabs }
          if !tabs.isEmpty {
            session.profiles.append(OpenProfile(browser: browser, profile: profile, tabs: tabs))
          }
        }
        if let front = owners.compactMap(\.self).first {
          frontProfiles[pid] = .chromium(browser, profileDirectory: front)
        } else if windows.contains(where: { !$0.isPrivate }) {
          session.notes.append(.unplacedWindows(browser))
        }
      case .refused:
        let open =
          profiles.count == 1
          ? [profiles[0].directory]
          : accessibility.compactMap {
            TabJoin.owner(ofWindowTitled: $0.title, browser: browser, profiles: profiles)
          }
        session.profiles += profiles.filter { open.contains($0.directory) }.map {
          OpenProfile(browser: browser, profile: $0, tabs: nil)
        }
        // Accessibility lists front to back, so the picker defaults to the profile whose
        // Automation note applies, not to None.
        if let front = open.first {
          frontProfiles[pid] = .chromium(browser, profileDirectory: front)
        } else {
          session.notes.append(.unplacedWindows(browser))
        }
      case .failed(let reason):
        session.notes.append(.unreadableTabs(browser, reason: reason))
      }
    }
    session.frontmost = onScreenOwners.lazy.compactMap { frontProfiles[$0] }.first
    return session
  }

  private enum ScriptRead {
    case read([ScriptWindow])
    /// Automation of the browser was refused (error -1743).
    case refused
    /// The reason reads as the end of a sentence.
    case failed(String)
  }

  /// Every window of the browser process `pid`, by process ID: an event sent by bundle ID can
  /// reach another process than the one Accessibility read (record 0010).
  private static func scriptWindows(of pid: pid_t) -> ScriptRead {
    guard let app = SBApplication(processIdentifier: pid) else {
      return .failed("it couldn’t be reached")
    }
    let failures = EventFailures()
    app.delegate = failures
    var windows: [ScriptWindow] = []
    if let elements = app.value(forKey: "windows") as? SBElementArray {
      for case let window as SBObject in elements {
        let tabs = window.value(forKey: "tabs") as? SBElementArray
        let titles = tabs?.array(byApplying: NSSelectorFromString("title")) as? [String] ?? []
        let addresses =
          tabs?.array(byApplying: NSSelectorFromString("URL")) as? [String] ?? []
        let active = window.value(forKey: "activeTab") as? SBObject
        windows.append(
          ScriptWindow(
            bounds: (window.value(forKey: "bounds") as? NSValue)?.rectValue ?? .null,
            isMinimized: window.value(forKey: "minimized") as? Bool ?? false,
            isPrivate: window.value(forKey: "mode") as? String == "incognito",
            activeTabTitle: active?.value(forKey: "title") as? String ?? "",
            tabs: zip(titles, addresses).map { CapturedTab(title: $0, address: $1) }))
        if failures.first != nil { break }
      }
    }
    switch failures.first {
    case nil: return .read(windows)
    // SBApplication.h documents the Apple event error number under ErrorNumber, not as the code.
    case let error? where error.userInfo["ErrorNumber"] as? Int == -1743: return .refused
    case let error?:
      let reason = error.localizedDescription
      let sentence = reason.prefix(1).lowercased() + reason.dropFirst()
      return .failed(sentence.hasSuffix(".") ? String(sentence.dropLast()) : sentence)
    }
  }

  /// Without a delegate, ScriptingBridge answers a failed event with nil, which reads the same as
  /// an empty reply.
  private final class EventFailures: NSObject, SBApplicationDelegate {
    var first: NSError?

    func eventDidFail(_ event: UnsafePointer<AppleEvent>, withError error: any Error) -> Any? {
      if first == nil { first = error as NSError }
      return nil
    }
  }

  /// A process's launch arguments, or nil when they can't be read.
  static func arguments(of pid: pid_t) -> [String]? {
    var mib = [CTL_KERN, KERN_PROCARGS2, pid]
    var size = 0
    guard sysctl(&mib, 3, nil, &size, nil, 0) == 0 else { return nil }
    var buffer = [UInt8](repeating: 0, count: size)
    let header = MemoryLayout<Int32>.size
    guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0, size > header else { return nil }
    // The argument count, the executable's path padded with NULs, then each argument.
    let count = buffer.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
    return buffer[header..<size].split(separator: 0).dropFirst().prefix(Int(count)).map {
      String(decoding: $0, as: UTF8.self)
    }
  }
}
