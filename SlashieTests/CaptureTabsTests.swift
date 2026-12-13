import Foundation
import Testing

@testable import Slashie

struct CaptureTabsTests {
  private static let acme = BrowserProfile(directory: "Default", name: "Acme Work", account: nil)
  private static let contoso = BrowserProfile(
    directory: "Profile 1", name: "Contoso Client", account: nil)
  private static let left = CGRect(x: 0, y: 25, width: 800, height: 600)
  private static let right = CGRect(x: 800, y: 25, width: 800, height: 600)

  private static func script(
    _ activeTabTitle: String, at bounds: CGRect = left, isMinimized: Bool = false,
    isPrivate: Bool = false
  ) -> ScriptWindow {
    ScriptWindow(
      bounds: bounds, isMinimized: isMinimized, isPrivate: isPrivate,
      activeTabTitle: activeTabTitle,
      tabs: [CapturedTab(title: activeTabTitle, address: "https://example.com")])
  }

  /// A window titled as Chrome titles it with several profiles: `<page> - Google Chrome - <name>`.
  private static func accessibility(
    _ page: String, _ profile: BrowserProfile, at frame: CGRect = left, isMinimized: Bool = false
  ) -> AccessibilityWindow {
    AccessibilityWindow(
      title: "\(page) - Google Chrome - \(profile.name)", frame: frame, isMinimized: isMinimized)
  }

  private static func join(
    _ windows: [ScriptWindow], _ accessibility: [AccessibilityWindow],
    profiles: [BrowserProfile] = [acme, contoso], browser: ChromiumBrowser = .chrome
  ) -> [String?] {
    TabJoin.profiles(of: windows, joinedTo: accessibility, browser: browser, profiles: profiles)
  }

  @Test func `windows at different bounds join by bounds`() {
    #expect(
      Self.join(
        [Self.script("Alpha", at: Self.left), Self.script("Beta", at: Self.right)],
        [
          Self.accessibility("Beta", Self.contoso, at: Self.right),
          Self.accessibility("Alpha", Self.acme, at: Self.left),
        ]) == ["Default", "Profile 1"])
  }

  @Test func `a bounds tie is broken by the active tab's title`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Beta")],
        [Self.accessibility("Beta", Self.contoso), Self.accessibility("Alpha", Self.acme)])
        == ["Default", "Profile 1"])
  }

  @Test func `a minimized window joins only a minimized one`() {
    #expect(
      Self.join(
        [Self.script("Alpha", isMinimized: true)], [Self.accessibility("Alpha", Self.acme)])
        == [nil])
  }

  @Test func `a tie of one profile gives every window that profile`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Alpha")],
        [Self.accessibility("Alpha", Self.acme), Self.accessibility("Alpha", Self.acme)])
        == ["Default", "Default"])
  }

  @Test func `a mixed-profile tie pairs by window order`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Alpha")],
        [Self.accessibility("Alpha", Self.contoso), Self.accessibility("Alpha", Self.acme)])
        == ["Profile 1", "Default"])
  }

  @Test func `a mixed-profile tie of unequal size leaves every window of it out`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Alpha"), Self.script("Alpha")],
        [Self.accessibility("Alpha", Self.contoso), Self.accessibility("Alpha", Self.acme)])
        == [nil, nil, nil])
  }

  // #189: the whole title is compared, not a prefix.
  @Test func `a page title that only starts the window title doesn't match it`() {
    let report = Self.accessibility("Report - Q3 - Acme Work", Self.contoso)
    #expect(
      Self.join(
        [Self.script("Report - Q3 - Acme Work"), Self.script("Report")],
        [report, Self.accessibility("Report", Self.acme)]) == ["Profile 1", "Default"])
    #expect(Self.join([Self.script("Report")], [report]) == [nil])
  }

  @Test(arguments: ["Audio playing", "Camera recording", "Tab content shared"])
  func `an alert marker after the page title still matches`(marker: String) {
    #expect(
      Self.join(
        [Self.script("Call")], [Self.accessibility("Call - \(marker)", Self.contoso)])
        == ["Profile 1"])
  }

  @Test func `a page whose own title ends like a marker still matches`() {
    #expect(
      Self.join(
        [Self.script("Song - Audio playing")],
        [Self.accessibility("Song - Audio playing", Self.acme)]) == ["Default"])
  }

  // #190: no fallback to the window's `name`, which AppleScript cuts short.
  @Test func `a window whose active tab has no title joins by bounds alone`() {
    #expect(
      Self.join([Self.script("")], [Self.accessibility("empty.html", Self.contoso)])
        == ["Profile 1"])
  }

  @Test func `an untitled window takes the window at its bounds that no titled one matched`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script(""), Self.script("Gamma")],
        [
          Self.accessibility("Alpha", Self.acme), Self.accessibility("empty.html", Self.contoso),
          Self.accessibility("Gamma", Self.acme),
        ]) == ["Default", "Profile 1", "Default"])
  }

  @Test func `an untitled window has no match where a titled window at its place found none`() {
    #expect(
      Self.join(
        [Self.script("Call"), Self.script("")],
        [Self.accessibility("Call - Speaking", Self.acme), Self.accessibility("blank", Self.acme)])
        == [nil, nil])
  }

  @Test func `untitled windows sharing bounds pair by window order`() {
    #expect(
      Self.join(
        [Self.script(""), Self.script("")],
        [Self.accessibility("a.html", Self.contoso), Self.accessibility("b.html", Self.acme)])
        == ["Profile 1", "Default"])
  }

  @Test func `a private window is dropped from either side`() {
    let incognito = AccessibilityWindow(
      title: "Alpha - Google Chrome (Incognito)", frame: Self.left, isMinimized: false)
    #expect(
      Self.join(
        [Self.script("Alpha", isPrivate: true), Self.script("Alpha")],
        [incognito, Self.accessibility("Alpha", Self.acme)]) == [nil, "Default"])
  }

  // #187: a candidate whose title gives no profile.
  @Test func `a tie with a candidate of no profile leaves the window out`() {
    let shared = BrowserProfile(directory: "Profile 2", name: "Acme Work", account: nil)
    #expect(
      Self.join(
        [Self.script("Alpha")], [Self.accessibility("Alpha", Self.acme)],
        profiles: [Self.acme, shared]) == [nil])
    let webApp = AccessibilityWindow(title: "Alpha", frame: Self.left, isMinimized: false)
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Alpha")],
        [Self.accessibility("Alpha", Self.acme), webApp]) == [nil, nil])
  }

  // #188: the join is one to one.
  @Test func `a second window can't claim an Accessibility window already joined`() {
    #expect(
      Self.join(
        [Self.script("Alpha"), Self.script("Alpha")], [Self.accessibility("Alpha", Self.acme)])
        == ["Default", nil])
  }

  @Test func `a window with no Accessibility match is left out of a browser of two profiles`() {
    #expect(Self.join([Self.script("Alpha")], []) == [nil])
  }

  @Test func `a browser of one profile keeps a window with no match, and drops private ones`() {
    let one = AccessibilityWindow(
      title: "Alpha - Microsoft Edge", frame: Self.right, isMinimized: false)
    #expect(
      Self.join(
        [
          Self.script("Alpha", at: Self.right), Self.script("Off Space"),
          Self.script("Alpha", isPrivate: true), Self.script("Alpha", at: Self.right),
        ], [one], profiles: [Self.acme], browser: .edge) == [
          "Default", "Default", nil, "Default",
        ])
  }

  @Test(arguments: [
    (["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"], true),
    (["Google Chrome", "--profile-directory=Default"], true),
    (["Google Chrome", "--user-data-dir=/tmp/automation", "--remote-debugging-port=9222"], false),
  ])
  func `only a process on the default data folder is read`(arguments: [String], isRead: Bool) {
    #expect(TabJoin.usesDefaultDataFolder(arguments: arguments) == isRead)
  }

  @Test func `a process's arguments are read`() throws {
    let arguments = try #require(SessionTabs.arguments(of: getpid()))
    #expect(arguments == CommandLine.arguments)
  }

  @Test
  func `non-web tabs are disabled, and tabs the workspace has or an earlier tab has are unchecked`()
  {
    var workspace = Workspace(name: "Acme", icon: "house")
    workspace.groups[0].items = [
      Item(kind: .tab(TabItem(title: "Plan", url: URL(string: "https://example.com/plan")!))),
      Item(kind: .tab(TabItem(title: "Home", url: URL(string: "https://example.com")!))),
    ]
    let tabs = [
      "chrome://newtab/", "chrome://settings", "about:blank", "file:///Users/me/a.html",
      "https://user:secret@example.com/", "https://example.com/plan", "https://example.com/",
      "https://example.com/docs", "https://EXAMPLE.com/docs",
    ].map { CapturedTab(title: "", address: $0) }

    #expect(
      TabListing.listings(tabs, savingTo: workspace) == [
        .notWebPage, .notWebPage, .notWebPage, .notWebPage, .notWebPage, .inWorkspace,
        .inWorkspace, .new, .repeated,
      ])
    #expect(
      TabListing.listings(Array(tabs[5...]), savingTo: nil) == [.new, .new, .new, .repeated])
  }

  @Test(arguments: [
    ("", "https://untitled.example.com/", "untitled.example.com"),
    ("Plan\n Q3", "https://example.com/plan", "Plan Q3"),
    ("", "chrome://newtab/", "chrome://newtab/"),
  ])
  func `a tab row's title is the saved title, else the address`(
    title: String, address: String, expected: String
  ) {
    #expect(CapturedTab(title: title, address: address).displayTitle == expected)
  }

  private static let chromeAcme = BrowserTarget.chromium(.chrome, profileDirectory: "Default")
  private static let edgeWork = BrowserTarget.chromium(.edge, profileDirectory: "Profile 1")

  @Test(arguments: [
    // The workspace's profile (nil: a new workspace, or one with none), the frontmost window's.
    (chromeAcme as BrowserTarget?, edgeWork as BrowserTarget?, chromeAcme as BrowserTarget?),
    (.safari, edgeWork, .safari),
    (nil, edgeWork, edgeWork),
    (nil, nil, nil),
  ])
  func `the profile picker defaults to the workspace's profile, else the frontmost window's`(
    saved: BrowserTarget?, frontmost: BrowserTarget?, expected: BrowserTarget?
  ) {
    let workspace = Workspace(name: "Acme", icon: "house", browserProfile: saved)
    #expect(SessionTabs.defaultProfile(savingTo: workspace, frontmost: frontmost) == expected)
    #expect(SessionTabs.defaultProfile(savingTo: nil, frontmost: frontmost) == frontmost)
  }

  @Test func `a profile is labelled by browser and display name, else by its folder`() {
    let browsers = [DetectedBrowser(browser: .chrome, profiles: .success([Self.acme]))]
    #expect(Self.chromeAcme.label(among: browsers) == "Google Chrome · Acme Work")
    #expect(Self.edgeWork.label(among: browsers) == "Microsoft Edge · Profile 1")
    #expect(BrowserTarget.safari.label(among: browsers) == "Safari · Default")
  }
}
