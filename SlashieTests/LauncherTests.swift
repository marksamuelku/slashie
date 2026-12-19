import Foundation
import Testing

@testable import Slashie

struct LauncherTests {
  let installed: URL
  let tabs: [Item]

  init() throws {
    installed = FileManager.default.temporaryDirectory
      .appending(path: UUID().uuidString).appending(path: "Slack.app")
    try FileManager.default.createDirectory(at: installed, withIntermediateDirectories: true)
    tabs = try ["one", "two", "three"].map {
      Item(kind: .tab(TabItem(title: $0, url: try #require(URL(string: "https://e.com/\($0)")))))
    }
  }

  private func launchPlan(
    _ items: [Item], _ profile: BrowserTarget?, installed: Set<ChromiumBrowser> = [],
    browsers: [DetectedBrowser] = []
  ) -> LaunchPlan {
    LaunchPlan(
      [LaunchGroup(items: items)], browserProfile: profile, installed: installed,
      browsers: browsers)
  }

  private func chrome(_ profiles: Result<[BrowserProfile], any Error>) -> [DetectedBrowser] {
    [DetectedBrowser(browser: .chrome, profiles: profiles)]
  }

  private let work = BrowserProfile(directory: "Profile 2", name: "Work", account: nil)

  @Test func `enabled apps open with their documents; missing ones fail`() {
    let ledger = URL(filePath: "/tmp/Ledger.xlsx")
    let frame = WindowFrame(
      display: TargetDisplay(id: UUID(), name: "Studio Display"),
      displaySize: .init(width: 2560, height: 1440), x: 0, y: 25, width: 1280, height: 1390)
    let slack = Item(
      kind: .app(AppItem(url: installed, name: "Slack", opens: [ledger], frame: frame)))
    let gone = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/Gone.app"), name: "Gone")))
    var off = Item(kind: .app(AppItem(url: installed, name: "Off")))
    off.isEnabled = false

    let plan = launchPlan([slack, gone, off], nil)

    #expect(
      plan.apps == [
        .init(
          item: slack.id, name: "Slack", app: installed, opens: [ledger], frame: frame,
          display: nil)
      ])
    #expect(plan.failures == [gone.id: "Gone wasn’t found at /nowhere/Gone.app."])
  }

  @Test func `each app carries its group's target display`() {
    let studio = TargetDisplay(id: UUID(), name: "Studio Display")
    let slack = Item(kind: .app(AppItem(url: installed, name: "Slack")))
    let mail = Item(kind: .app(AppItem(url: installed, name: "Mail")))

    let plan = LaunchPlan(
      [LaunchGroup(display: studio, items: [slack]), LaunchGroup(items: [mail])],
      browserProfile: nil, installed: [], browsers: [])

    #expect(plan.apps.map(\.display) == [studio, nil])
  }

  @Test func `enabled tabs open in order in a new window of the Chromium profile`() {
    var items = tabs
    items[1].isEnabled = false
    let profile = BrowserTarget.chromium(.chrome, profileDirectory: "Profile 2")

    let plan = launchPlan(
      items, profile, installed: [.chrome], browsers: chrome(.success([work])))

    let urls = [tabs[0].tabURL, tabs[2].tabURL]
    #expect(
      plan.tabs == [
        .init(profile: profile, urls: urls, items: [tabs[0].id, tabs[2].id], display: nil)
      ])
    #expect(plan.failures.isEmpty)
    #expect(
      LaunchPlan.chromiumArguments(profileDirectory: "Profile 2", urls: urls) == [
        "--profile-directory=Profile 2", "--new-window", "https://e.com/one",
        "https://e.com/three",
      ])
  }

  @Test func `Safari gets the tab URLs`() {
    let plan = launchPlan(tabs, .safari)

    #expect(
      plan.tabs == [
        .init(profile: .safari, urls: tabs.map(\.tabURL), items: tabs.map(\.id), display: nil)
      ])
  }

  @Test(
    arguments: [
      (nil, "Choose a browser profile in the workspace’s editor to open tabs."),
      (.chromium(.edge, profileDirectory: "Default"), "Microsoft Edge isn’t installed."),
      (
        .chromium(.chrome, profileDirectory: "Profile 9"),
        "The Google Chrome profile “Profile 9” no longer exists."
      ),
    ] as [(BrowserTarget?, String)])
  func `tabs that can't open each carry the reason`(profile: BrowserTarget?, message: String) {
    let plan = launchPlan(tabs, profile, installed: [.chrome], browsers: chrome(.success([work])))

    #expect(plan.tabs.isEmpty)
    #expect(plan.failures == Dictionary(uniqueKeysWithValues: tabs.map { ($0.id, message) }))
  }

  @Test func `a browser never opened has no profile to open`() {
    let plan = launchPlan(
      tabs, .chromium(.chrome, profileDirectory: "Default"), installed: [.chrome])

    #expect(plan.failures[tabs[0].id] == "The Google Chrome profile “Default” no longer exists.")
  }

  @Test func `an unreadable profile list doesn't open, so no profile is created`() {
    let plan = launchPlan(
      tabs, .chromium(.chrome, profileDirectory: "Profile 2"), installed: [.chrome],
      browsers: chrome(.failure(CocoaError(.fileReadNoPermission))))

    let message =
      "Couldn’t check that the Google Chrome profile still exists. Settings › Browsers says why."
    #expect(plan.tabs.isEmpty)
    #expect(plan.failures == Dictionary(uniqueKeysWithValues: tabs.map { ($0.id, message) }))
  }

  @Test func `each group with enabled tabs gets its own tab launch, with its target display`() {
    let studio = TargetDisplay(id: UUID(), name: "Studio Display")
    let slack = Item(kind: .app(AppItem(url: installed, name: "Slack")))
    var off = tabs[1]
    off.isEnabled = false

    let plan = LaunchPlan(
      [
        LaunchGroup(items: [tabs[0]]), LaunchGroup(items: [slack, off]),
        LaunchGroup(display: studio, items: [tabs[2]]),
      ], browserProfile: .safari, installed: [], browsers: [])

    #expect(
      plan.tabs == [
        .init(profile: .safari, urls: [tabs[0].tabURL], items: [tabs[0].id], display: nil),
        .init(profile: .safari, urls: [tabs[2].tabURL], items: [tabs[2].id], display: studio),
      ])
    #expect(plan.apps.map(\.item) == [slack.id])
  }

  @Test(
    arguments: [
      // The launch added no window.
      ([1, 2], [1, 2], nil),
      ([1, 2], [1, 2, 3], 3),
      // A browser restoring its last session: no window is the group's.
      ([1, 2], [1, 2, 3, 4], nil),
      // A window closed meanwhile doesn't hide the new one.
      ([1, 2], [2, 3], 3),
    ] as [(Set<Int>, Set<Int>, Int?)])
  func `a group's tabs window is the browser's one new window`(
    shown: Set<Int>, now: Set<Int>, expected: Int?
  ) {
    #expect(LaunchPlan.newWindow(shown: shown, now: now) == expected)
  }
}

extension Item {
  fileprivate var tabURL: URL {
    guard case .tab(let tab) = kind else { fatalError("not a tab") }
    return tab.url
  }
}
