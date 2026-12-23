import AppKit
import Observation

/// A running app as the capture sheet lists it, read when the sheet opens or rescans: an app that
/// quits while the sheet is up still saves from this.
struct CapturedApp: Hashable {
  /// The `.app` bundle.
  var url: URL
  var name: String
  var bundleIdentifier: String?
  var window: CapturedWindow

  /// What makes it the same app in the next scan: `isApp(at:)`'s rule.
  var bundlePath: String { url.resolvingSymlinksInPath().path }

  /// Every listed app starts checked except Finder, which runs whether or not a job needs it.
  var isCheckedByDefault: Bool { bundleIdentifier != "com.apple.finder" }

  /// Whether the sheet lists an app that shows in the Dock: an `.app` bundle, since a process
  /// with a Dock icon and no bundle (an emulator's binary) can't be opened again; not Slashie
  /// itself; and no browser, whose windows a capture reads as tabs instead.
  static func isListed(bundle: URL?, bundleIdentifier: String?, ownBundleIdentifier: String?)
    -> Bool
  {
    guard bundle?.pathExtension == "app" else { return false }
    guard let bundleIdentifier else { return true }
    return bundleIdentifier != ownBundleIdentifier
      && bundleIdentifier != BrowserTarget.safariBundleIdentifier
      && !ChromiumBrowser.allCases.contains { $0.bundleIdentifier == bundleIdentifier }
  }

  /// The listed running apps in the order they were launched, each with its front window.
  @MainActor static func readSession() async -> [CapturedApp] {
    let isAccessibilityGranted = Permission.accessibility.isGranted
    let displays = Display.connected()
    let running = NSWorkspace.shared.runningApplications
      .filter {
        $0.activationPolicy == .regular
          && isListed(
            bundle: $0.bundleURL, bundleIdentifier: $0.bundleIdentifier,
            ownBundleIdentifier: Bundle.main.bundleIdentifier)
      }
      .sorted { ($0.launchDate ?? .distantPast) < ($1.launchDate ?? .distantPast) }
    var apps: [CapturedApp] = []
    // One app at a time: a hung app delays the list by its Accessibility timeout. A task group
    // if that shows up.
    for app in running {
      guard let url = app.bundleURL else { continue }
      let pid = app.processIdentifier
      apps.append(
        CapturedApp(
          url: url, name: app.localizedName ?? url.deletingPathExtension().lastPathComponent,
          bundleIdentifier: app.bundleIdentifier,
          window: isAccessibilityGranted
            ? await WindowLayout.capturedWindow(pid: pid, displays: displays) : .unread))
    }
    return apps
  }
}

/// What Capture Current Session has read and checked, kept apart from the sheet so another
/// screen can scan, check and build a new workspace the same way. A scan replaces what was read and
/// never what the person chose.
@Observable @MainActor
final class SessionCapture {
  /// The workspace saved into; nil for a new one. Each has its own choices, so one picked by
  /// mistake takes nothing along.
  var savingTo: Workspace? {
    didSet { listTabs() }
  }
  /// Nil while the session is being read.
  private(set) var apps: [CapturedApp]?
  var savesFrames = true
  /// Nil while the browsers are being read.
  private(set) var session: SessionTabs? {
    didSet { listTabs() }
  }
  /// The open tabs of `profile`.
  private(set) var tabs: [ListedTab] = []
  /// The installed browsers' profiles, which name a picked profile with no window open.
  private(set) var browsers: [DetectedBrowser] = []
  /// The last scan ran without Accessibility, so its rows and notes ask for it.
  var lacksAccessibility = false
  private var choices: [Workspace.ID?: Choices] = [:]
  /// Picked by the person rather than read; a scan keeps them.
  private var addedApps: [CapturedApp] = []
  /// The number of whole-session scans started, so one that a later scan overtook lists nothing.
  private var scans = 0
  private var isScanningApps = false
  private var isScanningTabs = false

  /// Only what the person changed, so everything else follows the defaults for the latest scan.
  private struct Choices {
    /// By resolved bundle path.
    var apps: [String: Bool] = [:]
    /// `.some(nil)` once None is picked.
    var profile: BrowserTarget??
    /// Which copies of the page are checked, counted from its first in the list. None: the page is
    /// left out, however many copies a later scan finds.
    var copies: [Page: Set<Int>] = [:]
  }

  struct Page: Hashable {
    let profile: BrowserTarget?
    let address: URLComponents?
  }

  struct ListedTab: Hashable {
    let tab: CapturedTab
    let listing: TabListing
    let page: Page
    /// Which of the page's copies in the list it is, from 0.
    let copy: Int
  }

  init(savingTo: Workspace?) {
    self.savingTo = savingTo
  }

  /// Until the whole session is read, what is checked isn't known.
  var canSave: Bool {
    apps != nil && session != nil && (!checkedApps.isEmpty || !checkedTabs.isEmpty)
  }

  var checkedApps: [CapturedApp] { (apps ?? []).filter { self[isAppChecked: $0] } }

  /// The checked tabs of `profile`, by their place in its list.
  var checkedTabs: Set<Int> { Set(tabs.indices.filter { self[isTabChecked: tabs[$0]] }) }

  var pickedTabs: [CapturedTab] { tabs.filter { self[isTabChecked: $0] }.map(\.tab) }

  /// The Tabs section's profile; nil is None. A picked one no longer open gives way to the default.
  var profile: BrowserTarget? {
    get {
      if savingTo?.browserProfile == nil, let picked = choices[savingTo?.id]?.profile,
        picked == nil || session?.profiles.contains(where: { $0.target == picked }) == true
      {
        return picked
      }
      return SessionTabs.defaultProfile(savingTo: savingTo, frontmost: session?.frontmost)
    }
    set {
      choices[savingTo?.id, default: Choices()].profile = .some(newValue)
      listTabs()
    }
  }

  subscript(isAppChecked app: CapturedApp) -> Bool {
    get { choices[savingTo?.id]?.apps[app.bundlePath] ?? app.isCheckedByDefault }
    set { choices[savingTo?.id, default: Choices()].apps[app.bundlePath] = newValue }
  }

  /// By the tab, not its place in `tabs`: a row still on screen reads this after a rescan empties
  /// the list.
  subscript(isTabChecked listed: ListedTab) -> Bool {
    get {
      guard listed.listing != .notWebPage else { return false }
      return choices[savingTo?.id]?.copies[listed.page]?.contains(listed.copy)
        ?? (listed.listing == .new)
    }
    set {
      var copies = Set(
        tabs.filter { $0.page == listed.page && self[isTabChecked: $0] }.map(\.copy))
      if newValue { copies.insert(listed.copy) } else { copies.remove(listed.copy) }
      choices[savingTo?.id, default: Choices()].copies[listed.page] = copies
      // Its tabs are a choice too: another window in front at the next read mustn't swap them.
      choices[savingTo?.id, default: Choices()].profile = .some(listed.page.profile)
    }
  }

  /// What saving would change in `workspace`, nil for a new one.
  func changes(to workspace: Workspace?, group: LaunchGroup.ID?) -> CaptureChanges {
    guard let workspace else { return CaptureChanges(from: nil, to: self.workspace(named: "")) }
    var saved = workspace
    saved.addCapture(
      checkedApps, tabs: pickedTabs, profile: profile, to: group ?? workspace.groups[0].id,
      savesFrames: savesFrames)
    return CaptureChanges(from: workspace, to: saved)
  }

  /// A new workspace of the checked apps and tabs, opening its tabs in `profile`. `name` is
  /// already validated.
  func workspace(named name: String) -> Workspace {
    Workspace(
      name: name, capturing: checkedApps, tabs: pickedTabs, profile: profile,
      savesFrames: savesFrames)
  }

  /// Reads the session again. The apps list as soon as they are read: a browser can hold the tabs
  /// on macOS's Automation prompt.
  /// A scan started while one runs replaces it: the earlier may have read without Accessibility.
  func scan(
    readingApps readApps: () async -> [CapturedApp] = CapturedApp.readSession,
    readingTabs readTabs: @escaping @Sendable () async -> SessionTabs = SessionTabs.read
  ) async {
    scans += 1
    let scan = scans
    lacksAccessibility = !Permission.accessibility.isGranted
    apps = nil
    session = nil
    async let tabs = readTabs()
    let apps = await readApps()
    guard scan == scans else { return }
    list(apps)
    let browsers = ChromiumBrowser.detectInstalled()
    let session = await tabs
    guard scan == scans else { return }
    list(session, browsers: browsers)
  }

  /// Runs `scan` when Accessibility was granted since the last one: only then can it read more.
  func rescanOnGrant(isGranted: Bool, scan: () async -> Void) async {
    guard lacksAccessibility, isGranted else { return }
    lacksAccessibility = false
    await scan()
  }

  /// Reads the apps again with `read`; the tabs stay as they are. While an earlier apps scan runs
  /// it reads nothing: both would read the same apps.
  func scanApps(reading read: () async -> [CapturedApp]) async {
    guard !isScanningApps else { return }
    isScanningApps = true
    defer { isScanningApps = false }
    apps = nil
    list(await read())
  }

  /// Reads the tabs again with `read`; the apps stay as they are. While an earlier tabs scan runs
  /// it reads nothing: both would read the same tabs.
  func scanTabs(reading read: () async -> SessionTabs) async {
    guard !isScanningTabs else { return }
    isScanningTabs = true
    defer { isScanningTabs = false }
    session = nil
    list(await read(), browsers: ChromiumBrowser.detectInstalled())
  }

  /// Lists `running`, then the added apps not among them.
  func list(_ running: [CapturedApp]) {
    let paths = Set(running.map(\.bundlePath))
    apps = running + addedApps.filter { !paths.contains($0.bundlePath) }
  }

  func list(_ session: SessionTabs, browsers: [DetectedBrowser]) {
    // A copy's place in the last scan says nothing about this one: a page still wanted is its first
    // copy now.
    choices = choices.mapValues {
      var choices = $0
      choices.copies = choices.copies.mapValues { $0.isEmpty ? [] : [0] }
      return choices
    }
    self.browsers = browsers
    self.session = session
  }

  /// Checks each picked app, listing those that aren't yet.
  func add(_ picked: [AppItem]) {
    for item in picked {
      let app = CapturedApp(url: item.url, name: item.name, bundleIdentifier: nil, window: .none)
      self[isAppChecked: app] = true
      if !addedApps.contains(where: { $0.bundlePath == app.bundlePath }) { addedApps.append(app) }
      if apps?.contains(where: { $0.bundlePath == app.bundlePath }) == false { apps?.append(app) }
    }
  }

  private func listTabs() {
    let profile = profile
    let open = session?.profiles.first { $0.target == profile }?.tabs ?? []
    var copies: [Page: Int] = [:]
    tabs = zip(open, TabListing.listings(open, savingTo: savingTo)).map { tab, listing in
      let page = Page(profile: profile, address: TabItem.validatedURL(tab.address)?.webPage)
      defer { copies[page, default: 0] += 1 }
      return ListedTab(tab: tab, listing: listing, page: page, copy: copies[page, default: 0])
    }
  }
}

/// What saving a capture changes in a workspace, read off the merge itself, so that what the sheet
/// announces is what it saves.
struct CaptureChanges {
  private let apps: Int
  private let tabs: Int
  private let frames: Int
  private let isNewWorkspace: Bool

  /// `before` is nil for a new workspace.
  init(from before: Workspace?, to after: Workspace) {
    isNewWorkspace = before == nil
    apps = after.apps.count - (before?.apps.count ?? 0)
    tabs = after.tabs.count - (before?.tabs.count ?? 0)
    let listed = before?.apps ?? []
    let moved = after.apps.filter { new in
      listed.contains { $0.item.id == new.item.id && $0.app.frame != new.app.frame }
    }
    // By app, not by item: two groups can list the same one.
    frames = Set(moved.map { $0.app.url.resolvingSymlinksInPath().path }).count
  }

  var isEmpty: Bool { apps + tabs + frames == 0 }

  /// "2 new apps · 4 new tabs · 1 layout change", or "3 apps · 4 tabs" for a new workspace.
  var summary: AttributedString {
    var parts: [AttributedString] = []
    if isNewWorkspace {
      if apps > 0 { parts.append(AttributedString(localized: "^[\(apps) app](inflect: true)")) }
      if tabs > 0 { parts.append(AttributedString(localized: "^[\(tabs) tab](inflect: true)")) }
    } else {
      if apps > 0 { parts.append(AttributedString(localized: "^[\(apps) new app](inflect: true)")) }
      if tabs > 0 { parts.append(AttributedString(localized: "^[\(tabs) new tab](inflect: true)")) }
      if frames > 0 {
        parts.append(AttributedString(localized: "^[\(frames) layout change](inflect: true)"))
      }
    }
    guard var summary = parts.first else {
      return AttributedString(isNewWorkspace ? "Nothing selected" : "No changes")
    }
    for part in parts.dropFirst() { summary += AttributedString(" · ") + part }
    return summary
  }
}

/// An app's front window at the moment it was read.
enum CapturedWindow: Hashable {
  /// Without Accessibility nothing about the window can be read.
  case unread
  case none
  case minimized(title: String)
  /// Its frame would reopen stretched over the visible frame, so none is saved.
  case fullScreen(title: String)
  case shown(title: String, frame: WindowFrame)

  /// The frame to save; only a shown window has one.
  var frame: WindowFrame? {
    if case .shown(_, let frame) = self { frame } else { nil }
  }

  /// The secondary line; nil without Accessibility, or with no window.
  var title: String? {
    switch self {
    case .unread, .none: nil
    case .minimized(let title), .fullScreen(let title), .shown(let title, _): title
    }
  }

  /// "Studio Display · 1280 × 1390".
  var position: String {
    switch self {
    case .unread: "Position needs Accessibility"
    case .none: "No window"
    case .minimized: "Minimized"
    case .fullScreen: "Full screen"
    case .shown(_, let frame):
      "\(frame.display.name) · \(Int(frame.width.rounded())) × \(Int(frame.height.rounded()))"
    }
  }
}

extension Workspace {
  /// A new workspace holding the captured apps and tabs in one group, opening its tabs in
  /// `profile`.
  init(
    name: String, capturing apps: [CapturedApp], tabs: [CapturedTab], profile: BrowserTarget?,
    savesFrames: Bool
  ) {
    self.init(name: name, icon: "briefcase", browserProfile: profile)
    addCapture(apps, tabs: tabs, profile: nil, to: groups[0].id, savesFrames: savesFrames)
  }

  func lists(_ url: URL) -> Bool {
    apps.contains { $0.app.isApp(at: url) }
  }

  /// Whether a tab of this workspace shows the same page as `url` (`URL.webPage`): Chrome reports
  /// `https://github.com/` for a tab saved as `https://github.com`.
  func hasTab(showing url: URL) -> Bool {
    tabs.contains { $0.tab.url.webPage == url.webPage }
  }

  /// Adds the apps this workspace doesn't list yet to the end of `group`, with no documents and no
  /// note. An app it already lists keeps its place and gets the frame read, when one was; with
  /// `savesFrames` off no frame is saved or changed. Then the tabs whose URL it doesn't have yet,
  /// titled on one line as Add Tab does; one Add Tab would refuse is skipped. A workspace with no
  /// profile takes `profile` when a tab is added: with none, the picker's profile is only its
  /// default, which the person may never have chosen. One with a profile keeps it. Nothing is
  /// removed.
  mutating func addCapture(
    _ captured: [CapturedApp], tabs: [CapturedTab], profile: BrowserTarget?,
    to group: LaunchGroup.ID, savesFrames: Bool
  ) {
    for app in captured {
      let frame = savesFrames ? app.window.frame : nil
      guard lists(app.url) else {
        add([Item(kind: .app(AppItem(url: app.url, name: app.name, frame: frame)))], to: group)
        continue
      }
      guard let frame else { continue }
      for (item, var listed) in apps where listed.isApp(at: app.url) {
        listed.frame = frame
        updateItem(item.id) { $0.kind = .app(listed) }
      }
    }
    var pages = Set(self.tabs.map(\.tab.url.webPage))
    for tab in tabs {
      guard let url = TabItem.validatedURL(tab.address), pages.insert(url.webPage).inserted
      else { continue }
      browserProfile = browserProfile ?? profile
      add(
        [Item(kind: .tab(TabItem(title: TabItem.validatedTitle(tab.title, for: url), url: url)))],
        to: group)
    }
  }
}

extension AppItem {
  /// By resolved path: a saved bundle URL ends in a slash, and /Applications/Safari.app is a link
  /// to the copy that runs.
  func isApp(at bundle: URL) -> Bool {
    url.resolvingSymlinksInPath().path == bundle.resolvingSymlinksInPath().path
  }
}
