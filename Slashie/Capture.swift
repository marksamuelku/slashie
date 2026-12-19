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
/// screen can scan, check and build a new workspace the same way.
@Observable @MainActor
final class SessionCapture {
  /// The workspace saved into; nil for a new one. Changing it puts the Tabs section's profile and
  /// checks back at their defaults for it.
  var savingTo: Workspace? {
    didSet { resetTabs() }
  }
  /// Nil while the session is being read.
  var rows: [Row]?
  var savesFrames = true
  /// Nil while the browsers are being read.
  private(set) var session: SessionTabs?
  /// The installed browsers' profiles, which name a picked profile with no window open.
  private(set) var browsers: [DetectedBrowser] = []
  /// The Tabs section's profile; nil is None. Picking another puts its tabs at their default checks.
  var profile: BrowserTarget? {
    didSet {
      if profile != oldValue { checkedTabs = defaultChecks(for: profile) }
    }
  }
  /// The checked tabs of `profile`, by their place in its list.
  var checkedTabs: Set<Int> = []
  /// The last scan ran without Accessibility, so its rows and notes ask for it.
  var lacksAccessibility = false
  /// The number of whole-session scans started, so one that a later scan overtook lists nothing.
  private var scans = 0
  private var isScanningApps = false
  private var isScanningTabs = false

  struct Row {
    let app: CapturedApp
    var isChecked: Bool
  }

  init(savingTo: Workspace?) {
    self.savingTo = savingTo
  }

  /// Until the whole session is read, checks and the profile can be left from the last scan.
  var canSave: Bool {
    guard let rows, session != nil else { return false }
    return rows.contains(where: \.isChecked) || !checkedTabs.isEmpty
  }

  var checkedApps: [CapturedApp] { (rows ?? []).filter(\.isChecked).map(\.app) }

  var pickedTabs: [CapturedTab] {
    tabs(of: profile).enumerated().filter { checkedTabs.contains($0.offset) }.map(\.element)
  }

  /// Whether the tab at `index` in `profile`'s list is checked.
  subscript(isTabChecked index: Int) -> Bool {
    get { checkedTabs.contains(index) }
    set {
      if newValue { checkedTabs.insert(index) } else { checkedTabs.remove(index) }
    }
  }

  /// A new workspace of the checked apps and tabs, opening its tabs in `profile`. `name` is
  /// already validated.
  func workspace(named name: String) -> Workspace {
    Workspace(
      name: name, capturing: checkedApps, tabs: pickedTabs, profile: profile,
      savesFrames: savesFrames)
  }

  /// Reads the session again, every checkbox back at its default. The apps list as soon as they
  /// are read: a browser can hold the tabs on macOS's Automation prompt.
  /// A scan started while one runs replaces it: the earlier may have read without Accessibility.
  func scan(
    readingApps readApps: () async -> [CapturedApp] = CapturedApp.readSession,
    readingTabs readTabs: @escaping @Sendable () async -> SessionTabs = SessionTabs.read
  ) async {
    scans += 1
    let scan = scans
    lacksAccessibility = !Permission.accessibility.isGranted
    savesFrames = true
    rows = nil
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

  /// Runs `scan` when Accessibility was granted since the last one. Otherwise it does nothing: a
  /// scan would reset the person's checks.
  func rescanOnGrant(isGranted: Bool, scan: () async -> Void) async {
    guard lacksAccessibility, isGranted else { return }
    lacksAccessibility = false
    await scan()
  }

  /// Reads the apps again with `read`, each at its default check; the tabs stay as they are.
  /// While an earlier apps scan runs it reads nothing and returns false: the earlier one would
  /// land last and reset the checks made in between.
  func scanApps(reading read: () async -> [CapturedApp]) async -> Bool {
    guard !isScanningApps else { return false }
    isScanningApps = true
    defer { isScanningApps = false }
    rows = nil
    list(await read())
    return true
  }

  /// Reads the tabs again with `read`, the profile and checks back at their defaults; the apps
  /// stay as they are. While an earlier tabs scan runs it reads nothing: the earlier one would
  /// land last and reset the profile and checks picked in between.
  func scanTabs(reading read: () async -> SessionTabs) async {
    guard !isScanningTabs else { return }
    isScanningTabs = true
    defer { isScanningTabs = false }
    session = nil
    list(await read(), browsers: ChromiumBrowser.detectInstalled())
  }

  /// Lists `apps`, each at its default check.
  func list(_ apps: [CapturedApp]) {
    rows = apps.map { Row(app: $0, isChecked: $0.isCheckedByDefault) }
  }

  /// Lists `session`'s tabs, the profile and checks at their defaults.
  func list(_ session: SessionTabs, browsers: [DetectedBrowser]) {
    self.browsers = browsers
    self.session = session
    resetTabs()
  }

  private func tabs(of profile: BrowserTarget?) -> [CapturedTab] {
    session?.profiles.first { $0.target == profile }?.tabs ?? []
  }

  private func resetTabs() {
    let profile = SessionTabs.defaultProfile(savingTo: savingTo, frontmost: session?.frontmost)
    self.profile = profile
    checkedTabs = defaultChecks(for: profile)
  }

  private func defaultChecks(for profile: BrowserTarget?) -> Set<Int> {
    let listings = TabListing.listings(tabs(of: profile), savingTo: savingTo)
    return Set(listings.indices.filter { listings[$0] == .new })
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
  /// profile takes `profile` when tabs are added: with none, the picker's profile is only its
  /// default, which the person may never have chosen. One with a profile keeps it. Nothing is
  /// removed.
  mutating func addCapture(
    _ captured: [CapturedApp], tabs: [CapturedTab], profile: BrowserTarget?,
    to group: LaunchGroup.ID, savesFrames: Bool
  ) {
    if !tabs.isEmpty { browserProfile = browserProfile ?? profile }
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
    for tab in tabs {
      guard let url = TabItem.validatedURL(tab.address),
        !hasTab(showing: url)
      else { continue }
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
