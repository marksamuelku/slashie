import Foundation
import Testing

@testable import Slashie

struct SwitchBehaviorTests {
  private static let bundleIdentifiers = [
    "Notes": "com.apple.Notes", "Slack": "com.tinyspeck.slackmacgap", "Music": "com.apple.Music",
    "Finder": "com.apple.finder", "Chrome": "com.google.Chrome", "Safari": "com.apple.Safari",
    "Slashie": "dev.marksamuelku.Slashie",
  ]

  private func app(_ name: String, isEnabled: Bool = true) -> Item {
    Item(
      isEnabled: isEnabled,
      kind: .app(AppItem(url: URL(filePath: "/Applications/\(name).app"), name: name)))
  }

  /// The running apps `behavior` touches when a workspace listing `opening` opens beside one
  /// listing `other`.
  private func touched(
    _ behavior: SwitchBehavior, opening: [Item] = [], other: [Item],
    running: [String] = Array(bundleIdentifiers.keys), isAccessibilityGranted: Bool = true
  ) -> Set<String> {
    let workspaces = [opening, other].map {
      Workspace(name: "", icon: "briefcase", groups: [LaunchGroup(items: $0)])
    }
    let pids = behavior.apps(
      opening: workspaces[0].id, among: workspaces,
      running: running.enumerated().map {
        SwitchBehavior.RunningApp(
          bundleIdentifier: Self.bundleIdentifiers[$1]!, processIdentifier: pid_t($0))
      },
      isAccessibilityGranted: isAccessibilityGranted,
      ownBundleIdentifier: "dev.marksamuelku.Slashie",
      bundleIdentifier: { Self.bundleIdentifiers[$0.deletingPathExtension().lastPathComponent] })
    return Set(pids.map { running[Int($0)] })
  }

  @Test func `keep others open touches nothing`() {
    #expect(touched(.keep, other: [app("Notes")]).isEmpty)
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `another workspace's running app is hidden or quit`(behavior: SwitchBehavior) {
    #expect(touched(behavior, other: [app("Notes")]) == ["Notes"])
  }

  @Test func `an app the opening workspace lists, even turned off, is left alone`() {
    #expect(
      touched(
        .hide, opening: [app("Slack", isEnabled: false)], other: [app("Slack"), app("Notes")])
        == ["Notes"])
  }

  @Test func `an app another workspace has turned off isn't that workspace's`() {
    #expect(touched(.hide, other: [app("Notes", isEnabled: false)]).isEmpty)
  }

  @Test func `an app no workspace lists, or one not running, is never touched`() {
    #expect(touched(.quit, other: [app("Notes"), app("Gone")], running: ["Music"]).isEmpty)
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `browsers and Slashie are never touched, even when listed`(behavior: SwitchBehavior) {
    #expect(touched(behavior, other: [app("Chrome"), app("Safari"), app("Slashie")]).isEmpty)
  }

  @Test(arguments: [(SwitchBehavior.hide, ["Finder"]), (.quit, [])])
  func `Finder is hidden but never quit`(behavior: SwitchBehavior, expected: [String]) {
    #expect(touched(behavior, other: [app("Finder")]) == Set(expected))
  }

  @Test(arguments: [(SwitchBehavior.hide, []), (.quit, ["Notes"])])
  func `without Accessibility nothing is hidden, and apps still quit`(
    behavior: SwitchBehavior, expected: [String]
  ) {
    #expect(
      touched(behavior, other: [app("Notes")], isAccessibilityGranted: false) == Set(expected))
  }
}

struct SwitchBehaviorWindowTests {
  private static let work = BrowserTarget.chromium(.chrome, profileDirectory: "Profile 1")
  private static let client = BrowserTarget.chromium(.chrome, profileDirectory: "Profile 2")

  /// The profiles `behavior` touches when a workspace on `opening`, listing `openingApps`, opens
  /// beside workspaces on `others`.
  private func profiles(
    _ behavior: SwitchBehavior, opening: BrowserTarget?, openingApps: [Item] = [],
    others: [BrowserTarget?], isAccessibilityGranted: Bool = true
  ) -> Set<BrowserTarget> {
    let workspaces = ([opening] + others).enumerated().map {
      Workspace(
        name: "", icon: "briefcase", groups: [LaunchGroup(items: $0 == 0 ? openingApps : [])],
        browserProfile: $1)
    }
    return behavior.profiles(
      opening: workspaces[0].id, among: workspaces,
      isAccessibilityGranted: isAccessibilityGranted,
      bundleIdentifier: {
        ["Chrome": "com.google.Chrome", "Safari": "com.apple.Safari"][
          $0.deletingPathExtension().lastPathComponent]
      })
  }

  @Test func `keep others open touches no profile`() {
    #expect(profiles(.keep, opening: Self.work, others: [Self.client]).isEmpty)
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `another workspace's profile is touched, the opening one's isn't`(
    behavior: SwitchBehavior
  ) {
    #expect(profiles(behavior, opening: Self.work, others: [Self.client, nil]) == [Self.client])
  }

  @Test func `a profile the opening workspace shares is left alone`() {
    #expect(profiles(.hide, opening: Self.work, others: [Self.work, Self.client]) == [Self.client])
  }

  @Test(arguments: [("Safari", client), ("Chrome", BrowserTarget.safari)])
  func `a browser the opening workspace lists as an app, even turned off, keeps its windows`(
    name: String, expected: BrowserTarget
  ) {
    let listed = Item(
      isEnabled: false,
      kind: .app(AppItem(url: URL(filePath: "/Applications/\(name).app"), name: name)))
    #expect(
      profiles(.quit, opening: nil, openingApps: [listed], others: [Self.client, .safari])
        == [expected])
  }

  @Test func `an opening workspace with no profile counts every other one`() {
    #expect(profiles(.quit, opening: nil, others: [Self.work, .safari]) == [Self.work, .safari])
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `without Accessibility no window is touched`(behavior: SwitchBehavior) {
    #expect(
      profiles(behavior, opening: nil, others: [Self.work], isAccessibilityGranted: false)
        .isEmpty)
  }

  private static let recorded = [
    BrowserProfile(directory: "Profile 1", name: "Northwind Work", account: nil),
    BrowserProfile(directory: "Profile 2", name: "Contoso Client", account: nil),
    BrowserProfile(directory: "Profile 3", name: "Work", account: nil),
  ]

  // Titles as record 0007 recorded them.
  @Test(
    arguments: [
      ("Beta page - Google Chrome - Contoso Client", "com.google.Chrome", recorded, "Profile 2"),
      (
        "Beta page - Microsoft Edge - Contoso Client", "com.microsoft.edgemac", recorded,
        "Profile 2"
      ),
      ("Beta page - Google Chrome - Work", "com.google.Chrome", recorded, "Profile 3"),
      // Opened before a second profile existed: no suffix until the page reloads.
      ("Beta page - Google Chrome", "com.google.Chrome", recorded, nil),
      // A page title that ends in a profile name, without the browser's name before it.
      ("Notes - Contoso Client", "com.google.Chrome", recorded, nil),
      // The ending of Chrome, in Edge.
      ("Beta page - Google Chrome - Contoso Client", "com.microsoft.edgemac", recorded, nil),
      // One-profile titles, as scratch instances showed them (#165).
      ("Beta page - Google Chrome", "com.google.Chrome", [recorded[0]], "Profile 1"),
      ("Beta page - Microsoft Edge", "com.microsoft.edgemac", [recorded[0]], "Profile 1"),
      // A page whose own title holds a private mark, which counts only at the title's end.
      ("Notes (Private) - Google Chrome", "com.google.Chrome", [recorded[0]], "Profile 1"),
      // An installed web app's window, which lacks the browser's name.
      ("Meet call", "com.google.Chrome", [recorded[0]], nil),
      ("Beta page - Google Chrome", "com.google.Chrome", [], nil),
      (
        "Beta page - Google Chrome - Work", "com.google.Chrome",
        recorded + [BrowserProfile(directory: "Profile 4", name: "Work", account: nil)], nil
      ),
    ] as [(String, String, [BrowserProfile], String?)])
  func `a Chromium window belongs to the profile its title ends with`(
    title: String, bundleIdentifier: String, profiles: [BrowserProfile], expected: String?
  ) {
    let browser = ChromiumBrowser.allCases.first { $0.bundleIdentifier == bundleIdentifier }!
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: title, browserBundleIdentifier: bundleIdentifier,
        browsers: [DetectedBrowser(browser: browser, profiles: .success(profiles))])
        == expected.map { .chromium(browser, profileDirectory: $0) })
  }

  @Test func `a browser whose profiles can't be read owns no window, even with one profile`() {
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: "Beta page - Google Chrome", browserBundleIdentifier: "com.google.Chrome",
        browsers: [
          DetectedBrowser(browser: .chrome, profiles: .failure(CocoaError(.fileReadNoPermission)))
        ])
        == nil)
  }

  @Test func `Safari owns all its windows, and other apps own none`() {
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: "Beta page", browserBundleIdentifier: "com.apple.Safari", browsers: [])
        == .safari)
    // Safari's title is the bare page title, so a Chromium mark there is the page's own text.
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: "Notes (Private)", browserBundleIdentifier: "com.apple.Safari",
        browsers: [])
        == .safari)
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: "Beta page - Google Chrome - Work",
        browserBundleIdentifier: "com.apple.Notes",
        browsers: [])
        == nil)
  }

  @Test(arguments: [
    // Chromium's accessible title for an Incognito window.
    ("Beta page - Google Chrome (Incognito)", "com.google.Chrome"),
    ("Beta page - Google Chrome (Guest)", "com.google.Chrome"),
    ("Beta page - Microsoft Edge (InPrivate)", "com.microsoft.edgemac"),
    ("Beta page - Brave (Private)", "com.brave.Browser"),
    ("Beta page, Private Browsing", "com.apple.Safari"),
  ])
  func `a private or Guest window belongs to no profile, even in a one-profile browser`(
    title: String, bundleIdentifier: String
  ) {
    #expect(
      SwitchBehavior.owner(
        ofWindowTitled: title, browserBundleIdentifier: bundleIdentifier,
        browsers: ChromiumBrowser.allCases.map {
          DetectedBrowser(browser: $0, profiles: .success([Self.recorded[0]]))
        })
        == nil)
  }
}
