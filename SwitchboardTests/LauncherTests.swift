import Foundation
import Testing

@testable import Switchboard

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

  private func workspace(_ items: [Item], _ profile: BrowserTarget?) -> Workspace {
    Workspace(name: "Acme", icon: "briefcase", items: items, browserProfile: profile)
  }

  private func chrome(_ profiles: Result<[BrowserProfile], any Error>) -> [DetectedBrowser] {
    [DetectedBrowser(browser: .chrome, profiles: profiles)]
  }

  private let work = BrowserProfile(directory: "Profile 2", name: "Work", account: nil)

  @Test func `enabled apps open with their documents; missing ones fail`() {
    let ledger = URL(filePath: "/tmp/Ledger.xlsx")
    let slack = Item(kind: .app(AppItem(url: installed, name: "Slack", opens: [ledger])))
    let gone = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/Gone.app"), name: "Gone")))
    var off = Item(kind: .app(AppItem(url: installed, name: "Off")))
    off.isEnabled = false

    let plan = LaunchPlan(workspace([slack, gone, off], nil), installed: [], browsers: [])

    #expect(
      plan.apps == [.init(item: slack.id, name: "Slack", app: installed, opens: [ledger])])
    #expect(plan.failures == [gone.id: "Gone wasn’t found at /nowhere/Gone.app."])
  }

  @Test func `enabled tabs open in order in a new window of the Chromium profile`() {
    var items = tabs
    items[1].isEnabled = false

    let plan = LaunchPlan(
      workspace(items, .chromium(.chrome, profileDirectory: "Profile 2")),
      installed: [.chrome], browsers: chrome(.success([work])))

    #expect(
      plan.tabs
        == .chromium(
          .chrome,
          arguments: [
            "--profile-directory=Profile 2", "--new-window", "https://e.com/one",
            "https://e.com/three",
          ],
          items: [tabs[0].id, tabs[2].id]))
    #expect(plan.failures.isEmpty)
  }

  @Test func `Safari gets the tab URLs`() {
    let plan = LaunchPlan(workspace(tabs, .safari), installed: [], browsers: [])

    #expect(plan.tabs == .safari(urls: tabs.map(\.tabURL), items: tabs.map(\.id)))
  }

  @Test(
    arguments: [
      (nil, "Choose a browser profile in the inspector to open tabs."),
      (.chromium(.edge, profileDirectory: "Default"), "Microsoft Edge isn’t installed."),
      (
        .chromium(.chrome, profileDirectory: "Profile 9"),
        "The Google Chrome profile “Profile 9” no longer exists."
      ),
    ] as [(BrowserTarget?, String)])
  func `tabs that can't open each carry the reason`(profile: BrowserTarget?, message: String) {
    let plan = LaunchPlan(
      workspace(tabs, profile), installed: [.chrome], browsers: chrome(.success([work])))

    #expect(plan.tabs == nil)
    #expect(plan.failures == Dictionary(uniqueKeysWithValues: tabs.map { ($0.id, message) }))
  }

  @Test func `a browser never opened has no profile to open`() {
    let plan = LaunchPlan(
      workspace(tabs, .chromium(.chrome, profileDirectory: "Default")), installed: [.chrome],
      browsers: [])

    #expect(plan.failures[tabs[0].id] == "The Google Chrome profile “Default” no longer exists.")
  }

  @Test func `an unreadable profile list doesn't open, so no profile is created`() {
    let plan = LaunchPlan(
      workspace(tabs, .chromium(.chrome, profileDirectory: "Profile 2")),
      installed: [.chrome], browsers: chrome(.failure(CocoaError(.fileReadNoPermission))))

    #expect(plan.tabs == nil)
    #expect(plan.failures.count == tabs.count)
  }

  @Test func `no enabled tabs needs no profile`() {
    let plan = LaunchPlan(workspace([], nil), installed: [], browsers: [])

    #expect(plan.tabs == nil)
    #expect(plan.failures.isEmpty)
  }
}

extension Item {
  fileprivate var tabURL: URL {
    guard case .tab(let tab) = kind else { fatalError("not a tab") }
    return tab.url
  }
}
