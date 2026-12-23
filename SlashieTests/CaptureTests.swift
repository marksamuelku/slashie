import Foundation
import SwiftUI
import Testing

@testable import Slashie

struct CaptureTests {
  private static let studio = TargetDisplay(id: UUID(), name: "Studio Display")

  private static func frame(x: Double) -> WindowFrame {
    WindowFrame(
      display: studio, displaySize: .init(width: 2560, height: 1440), x: x, y: 25, width: 1280,
      height: 1390)
  }

  private static func captured(
    _ name: String, _ window: CapturedWindow = .none, bundleIdentifier: String? = nil
  ) -> CapturedApp {
    CapturedApp(
      url: URL(filePath: "/Applications/\(name).app"), name: name,
      bundleIdentifier: bundleIdentifier, window: window)
  }

  private static func appItem(_ name: String, frame: WindowFrame? = nil) -> Item {
    // Saved with a trailing slash, unlike the bundle URLs `captured` makes.
    Item(
      kind: .app(
        AppItem(url: URL(filePath: "/Applications/\(name).app/"), name: name, frame: frame)))
  }

  private static func apps(_ group: LaunchGroup) -> [AppItem] { group.apps.map(\.app) }

  @Test(arguments: [
    ("/Applications/Tool.app/", nil as String?, true),
    ("/Applications/Notes.app/", "com.apple.Notes", true),
    ("/opt/emulator/qemu-system-aarch64/", nil, false),
    ("/Applications/Slashie.app/", "com.example.Slashie", false),
    ("/Applications/Google Chrome.app/", "com.google.Chrome", false),
    ("/Applications/Safari.app/", "com.apple.Safari", false),
  ])
  func `every Dock app is listed but bare binaries, Slashie and the browsers`(
    bundle: String, bundleIdentifier: String?, isListed: Bool
  ) {
    #expect(
      CapturedApp.isListed(
        bundle: URL(filePath: bundle), bundleIdentifier: bundleIdentifier,
        ownBundleIdentifier: "com.example.Slashie") == isListed)
  }

  @Test(arguments: [("com.apple.finder", false), ("com.apple.Notes", true)])
  func `every app starts checked but Finder`(bundleIdentifier: String, isChecked: Bool) {
    #expect(
      Self.captured("App", bundleIdentifier: bundleIdentifier).isCheckedByDefault == isChecked)
  }

  @Test(arguments: [
    (CapturedWindow.unread, "Position needs Accessibility", nil as String?),
    (.none, "No window", nil),
    (.minimized(title: "Notes"), "Minimized", "Notes"),
    (.fullScreen(title: "Notes"), "Full screen", "Notes"),
    (.shown(title: "Plan.md", frame: frame(x: 0)), "Studio Display · 1280 × 1390", "Plan.md"),
  ])
  func `a row shows the front window's position and title`(
    window: CapturedWindow, position: String, title: String?
  ) {
    #expect(window.position == position)
    #expect(window.title == title)
  }

  @Test func `a new workspace holds the checked apps in one group, in order, with their frames`() {
    let workspace = Workspace(
      name: "Acme",
      capturing: [
        Self.captured("Notes", .shown(title: "", frame: Self.frame(x: 0))),
        Self.captured("Slack", .unread),
      ], tabs: [], profile: nil, savesFrames: true)

    #expect(workspace.icon == "briefcase")
    #expect(workspace.groups.count == 1)
    #expect(Self.apps(workspace.groups[0]).map(\.name) == ["Notes", "Slack"])
    #expect(Self.apps(workspace.groups[0]).map(\.frame) == [Self.frame(x: 0), nil])
  }

  @Test(arguments: [
    // Read window, Save window positions, the frame the listed app ends with.
    (CapturedWindow.shown(title: "", frame: frame(x: 640)), true, frame(x: 640)),
    (.minimized(title: ""), true, frame(x: 0)),
    (.unread, true, frame(x: 0)),
    (.shown(title: "", frame: frame(x: 640)), false, frame(x: 0)),
  ])
  func `an app the workspace lists keeps its place and takes only a frame read`(
    window: CapturedWindow, savesFrames: Bool, expected: WindowFrame
  ) {
    var notes = Self.appItem("Notes", frame: Self.frame(x: 0))
    notes.isEnabled = false
    var workspace = Workspace(name: "Acme", icon: "house")
    workspace.groups = [
      LaunchGroup(name: "Main", items: [Self.appItem("Mail"), notes]),
      LaunchGroup(name: "Writing", items: [Self.appItem("Pages")]),
    ]

    workspace.addCapture(
      [Self.captured("Notes", window)], tabs: [], profile: nil, to: workspace.groups[1].id,
      savesFrames: savesFrames)

    #expect(workspace.groups.map { Self.apps($0).map(\.name) } == [["Mail", "Notes"], ["Pages"]])
    #expect(workspace.groups[0].items[1].id == notes.id)
    #expect(workspace.groups[0].items[1].isEnabled == false)
    #expect(Self.apps(workspace.groups[0])[1].frame == expected)
  }

  @Test(arguments: [(true, frame(x: 640) as WindowFrame?), (false, nil)])
  func `a new app goes to the end of the picked group, and nothing is removed`(
    savesFrames: Bool, frame: WindowFrame?
  ) {
    var workspace = Workspace(name: "Acme", icon: "house")
    workspace.groups = [
      LaunchGroup(name: "Main", items: [Self.appItem("Mail")]),
      LaunchGroup(name: "Writing", items: [Self.appItem("Pages")]),
    ]

    workspace.addCapture(
      [
        Self.captured("Notes", .shown(title: "", frame: Self.frame(x: 640))),
        Self.captured("Notes", .shown(title: "", frame: Self.frame(x: 640))),
      ], tabs: [], profile: nil, to: workspace.groups[1].id, savesFrames: savesFrames)

    #expect(workspace.groups.map { Self.apps($0).map(\.name) } == [["Mail"], ["Pages", "Notes"]])
    #expect(Self.apps(workspace.groups[1])[1].frame == frame)
  }

  private static let acme = BrowserTarget.chromium(.chrome, profileDirectory: "Default")

  private static func tabs(_ group: LaunchGroup) -> [TabItem] { group.tabs.map(\.tab) }

  @Test func `a new workspace holds the checked tabs after the apps and opens them in the profile`()
  {
    let workspace = Workspace(
      name: "Acme", capturing: [Self.captured("Notes")],
      tabs: [
        CapturedTab(title: "Plan\n  Q3", address: "https://example.com/plan"),
        CapturedTab(title: "", address: "https://example.com/board"),
      ], profile: Self.acme, savesFrames: true)

    #expect(workspace.browserProfile == Self.acme)
    #expect(workspace.groups.count == 1)
    #expect(workspace.groups[0].items.count == 3)
    #expect(
      Self.tabs(workspace.groups[0]) == [
        TabItem(title: "Plan Q3", url: URL(string: "https://example.com/plan")!),
        TabItem(title: "example.com/board", url: URL(string: "https://example.com/board")!),
      ])
  }

  @Test func `a captured tab the workspace has, or Add Tab would refuse, is skipped`() {
    var workspace = Workspace(name: "Acme", icon: "house")
    workspace.groups = [
      LaunchGroup(
        name: "Main",
        items: [
          Item(
            kind: .tab(TabItem(title: "Plan", url: URL(string: "https://example.com/plan")!))),
          Item(kind: .tab(TabItem(title: "Home", url: URL(string: "https://example.com")!))),
        ]),
      LaunchGroup(name: "Reading"),
    ]

    workspace.addCapture(
      [],
      tabs: [
        CapturedTab(title: "Plan again", address: "https://example.com/plan"),
        CapturedTab(title: "Home", address: "https://example.com/"),
        CapturedTab(title: "Settings", address: "chrome://settings"),
        CapturedTab(title: "Docs", address: "https://example.com/docs"),
        CapturedTab(title: "Docs twice", address: "https://example.com/docs"),
      ], profile: nil, to: workspace.groups[1].id, savesFrames: true)

    #expect(Self.tabs(workspace.groups[0]).map(\.title) == ["Plan", "Home"])
    #expect(Self.tabs(workspace.groups[1]).map(\.title) == ["Docs"])
  }

  @Test(arguments: [
    // The workspace's profile, the one picked, whether a tab is saved, the profile it ends with.
    (nil as BrowserTarget?, acme as BrowserTarget?, true, acme as BrowserTarget?),
    (nil, acme, false, nil),
    (BrowserTarget.safari, acme, true, .safari),
    (acme, nil, true, acme),
  ])
  func `an existing workspace takes the picked profile only when it has none and gets a tab`(
    saved: BrowserTarget?, picked: BrowserTarget?, savesTab: Bool, expected: BrowserTarget?
  ) {
    var workspace = Workspace(name: "Acme", icon: "house", browserProfile: saved)

    workspace.addCapture(
      [], tabs: savesTab ? [CapturedTab(title: "Docs", address: "https://example.com/docs")] : [],
      profile: picked, to: workspace.groups[0].id, savesFrames: true)

    #expect(workspace.browserProfile == expected)
  }

  @Test func `a checked tab the workspace already has doesn't give it a profile`() {
    var workspace = Self.saved
    workspace.browserProfile = nil

    workspace.addCapture(
      [], tabs: [CapturedTab(title: "Docs", address: "https://example.com/docs")],
      profile: Self.contoso, to: workspace.groups[0].id, savesFrames: true)

    #expect(workspace.browserProfile == nil)
  }

  /// Lists Mail with a frame, in both groups, Notes with none, and the Docs page.
  private static let studioWorkspace: Workspace = {
    var workspace = Workspace(name: "Studio", icon: "house")
    workspace.groups = [
      LaunchGroup(
        name: "Main",
        items: [
          appItem("Mail", frame: frame(x: 0)), appItem("Notes"),
          Item(kind: .tab(TabItem(title: "Docs", url: URL(string: "https://example.com/docs")!))),
        ]),
      LaunchGroup(name: "Writing", items: [appItem("Mail", frame: frame(x: 0))]),
    ]
    return workspace
  }()

  @MainActor
  @Test(
    arguments: [
      // The front windows read, the pages open, Save window positions, the summary, whether nothing
      // changes. Every app and page read is checked.
      ([("Mail", frame(x: 0))], ["docs"], true, "No changes", true),
      ([("Mail", frame(x: 640))], ["docs"], true, "1 layout change", false),
      ([("Mail", frame(x: 640))], ["docs"], false, "No changes", true),
      ([("Mail", nil), ("Notes", nil)], [], true, "No changes", true),
      (
        [("Mail", frame(x: 640)), ("Notes", frame(x: 0)), ("Pages", frame(x: 0)), ("Slack", nil)],
        ["docs", "plan", "plan", "board"], true,
        "2 new apps · 2 new tabs · 2 layout changes", false
      ),
      ([], ["plan"], true, "1 new tab", false),
    ] as [([(String, WindowFrame?)], [String], Bool, String, Bool)])
  func `the summary counts what the save then changes`(
    windows: [(String, WindowFrame?)], pages: [String], savesFrames: Bool, summary: String,
    isEmpty: Bool
  ) {
    let before = Self.studioWorkspace
    let writing = before.groups[1].id
    let capture = SessionCapture(savingTo: before)
    capture.list(
      windows.map { name, frame in
        Self.captured(name, frame.map { .shown(title: "", frame: $0) } ?? .unread)
      })
    let chrome = OpenProfile(
      browser: .chrome, profile: BrowserProfile(directory: "Default", name: "Acme Work"),
      tabs: pages.map { CapturedTab(title: $0, address: "https://example.com/\($0)") })
    capture.list(SessionTabs(profiles: [chrome], frontmost: Self.acme), browsers: [])
    for index in pages.indices { capture[isTabChecked: capture.tabs[index]] = true }
    capture.savesFrames = savesFrames

    let changes = capture.changes(to: before, group: writing)
    #expect(String(changes.summary.characters) == summary)
    #expect(changes.isEmpty == isEmpty)

    let hub = Hub(
      store: WorkspaceStore(
        fileURL: URL.temporaryDirectory.appending(path: "\(UUID())/workspaces.json")),
      settings: AppSettings(
        fileURL: URL.temporaryDirectory.appending(path: "\(UUID())/settings.json"), workspaces: []))
    hub.store.workspaces = [before]
    hub.addCapture(
      capture.checkedApps, tabs: capture.pickedTabs, profile: capture.profile, to: before.id,
      group: writing, savesFrames: savesFrames)
    let after = hub.store.workspaces[0]
    #expect((after == before) == isEmpty)
    #expect(
      String(CaptureChanges(from: before, to: after).summary.characters) == summary)
    #expect(after.groups[0].items.map(\.id) == before.groups[0].items.map(\.id))
    #expect(hub.selection == before.id)
    #expect(hub.toast == nil)
  }

  @MainActor @Test func `a new workspace's summary counts all it gets`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list([Self.captured("Notes", .shown(title: "", frame: Self.frame(x: 0)))])
    capture.list(Self.session(frontmost: Self.acme), browsers: [])
    #expect(
      String(capture.changes(to: nil, group: nil).summary.characters) == "1 app · 2 tabs")

    capture[isAppChecked: Self.captured("Notes")] = false
    capture.profile = nil
    #expect(
      String(capture.changes(to: nil, group: nil).summary.characters) == "Nothing selected")
  }

  @Test func `a new workspace takes the picked profile even with no tab`() {
    let workspace = Workspace(
      name: "Acme", capturing: [Self.captured("Notes")], tabs: [], profile: Self.acme,
      savesFrames: true)
    #expect(workspace.browserProfile == Self.acme)
  }

  private static let contoso = BrowserTarget.chromium(.chrome, profileDirectory: "Profile 1")

  private static func session(frontmost: BrowserTarget?) -> SessionTabs {
    SessionTabs(
      profiles: [
        OpenProfile(
          browser: .chrome,
          profile: BrowserProfile(directory: "Default", name: "Acme Work"),
          tabs: [
            CapturedTab(title: "Plan", address: "https://example.com/plan"),
            CapturedTab(title: "Settings", address: "chrome://settings"),
            CapturedTab(title: "Docs", address: "https://example.com/docs"),
            CapturedTab(title: "Plan again", address: "https://example.com/plan"),
          ]),
        OpenProfile(
          browser: .chrome,
          profile: BrowserProfile(directory: "Profile 1", name: "Contoso"),
          tabs: [CapturedTab(title: "Board", address: "https://example.com/board")]),
      ], frontmost: frontmost)
  }

  /// A workspace on Acme that already has the Docs tab.
  private static let saved: Workspace = {
    var workspace = Workspace(name: "Acme", icon: "house", browserProfile: acme)
    workspace.add(
      [Item(kind: .tab(TabItem(title: "Docs", url: URL(string: "https://example.com/docs")!)))],
      to: workspace.groups[0].id)
    return workspace
  }()

  @MainActor @Test func `listed apps start at their default checks`() {
    let capture = SessionCapture(savingTo: nil)

    capture.list([
      Self.captured("Notes"), Self.captured("Finder", bundleIdentifier: "com.apple.finder"),
    ])

    #expect(capture.checkedApps.map(\.name) == ["Notes"])
  }

  @MainActor @Test func `an apps scan started while one runs reads nothing`() async {
    let capture = SessionCapture(savingTo: nil)
    capture.list([])
    let (reads, reader) = AsyncStream.makeStream(of: [CapturedApp].self)
    let first = Task {
      await capture.scanApps {
        for await apps in reads { return apps }
        return []
      }
    }
    while capture.apps != nil { await Task.yield() }

    await capture.scanApps { [Self.captured("Mail")] }
    #expect(capture.apps == nil)
    reader.yield([Self.captured("Notes")])
    await first.value

    #expect(capture.apps?.map(\.name) == ["Notes"])
  }

  @MainActor @Test func `a tabs scan started while one runs reads nothing`() async {
    let capture = SessionCapture(savingTo: nil)
    capture.list(SessionTabs(), browsers: [])
    let (reads, reader) = AsyncStream.makeStream(of: SessionTabs.self)
    let first = Task {
      await capture.scanTabs {
        for await session in reads { return session }
        return SessionTabs()
      }
    }
    while capture.session != nil { await Task.yield() }

    var secondRead = false
    await capture.scanTabs {
      secondRead = true
      return SessionTabs()
    }
    reader.yield(Self.session(frontmost: nil))
    await first.value

    #expect(!secondRead)
    #expect(capture.session?.profiles.isEmpty == false)
  }

  @MainActor @Test func `a session read without Accessibility is read again once it is granted`()
    async
  {
    let capture = SessionCapture(savingTo: nil)
    capture.lacksAccessibility = true
    var scans = 0

    await capture.rescanOnGrant(isGranted: false) { scans += 1 }
    #expect(scans == 0)

    await capture.rescanOnGrant(isGranted: true) { scans += 1 }
    #expect(scans == 1)

    await capture.rescanOnGrant(isGranted: true) { scans += 1 }
    #expect(scans == 1)
  }

  @MainActor @Test(arguments: [true, false])
  func `a scan the grant started keeps its result when the one before it ends later`(
    isGrantedDuringApps: Bool
  ) async {
    let capture = SessionCapture(savingTo: nil)
    let mail = Self.captured("Mail")
    capture.list([mail])
    capture[isAppChecked: mail] = false
    let (appReads, appReader) = AsyncStream.makeStream(of: [CapturedApp].self)
    let (tabReads, tabReader) = AsyncStream.makeStream(of: SessionTabs.self)
    let first = Task {
      await capture.scan(
        readingApps: {
          for await apps in appReads { return apps }
          return []
        },
        readingTabs: {
          for await session in tabReads { return session }
          return SessionTabs()
        })
    }
    while capture.apps != nil { await Task.yield() }
    if !isGrantedDuringApps {
      appReader.yield([Self.captured("Notes")])
      while capture.apps == nil { await Task.yield() }
    }

    capture.lacksAccessibility = true
    await capture.rescanOnGrant(isGranted: true) {
      await capture.scan(
        readingApps: { [mail] }, readingTabs: { Self.session(frontmost: nil) })
    }
    appReader.yield([Self.captured("Notes")])
    tabReader.yield(SessionTabs())
    await first.value

    #expect(capture.apps?.map(\.name) == ["Mail"])
    #expect(capture.checkedApps.isEmpty)
    #expect(capture.session?.profiles.isEmpty == false)
  }

  @MainActor
  @Test(arguments: [
    // Whether it saves into a workspace, the profile the Tabs section starts on, its checks.
    (false, contoso, [0] as Set<Int>),
    (true, acme, [0] as Set<Int>),
  ])
  func `the tabs start on the default profile with only its new web pages checked`(
    savesIntoWorkspace: Bool, profile: BrowserTarget, checked: Set<Int>
  ) {
    let capture = SessionCapture(savingTo: savesIntoWorkspace ? Self.saved : nil)

    capture.list(Self.session(frontmost: Self.contoso), browsers: [])

    #expect(capture.profile == profile)
    #expect(capture.checkedTabs == checked)
  }

  @MainActor @Test func `a new workspace's tabs leave out only repeats and non-web pages`() {
    let capture = SessionCapture(savingTo: nil)

    capture.list(Self.session(frontmost: Self.acme), browsers: [])

    #expect(capture.checkedTabs == [0, 2])
  }

  @MainActor @Test func `checking or unchecking one tab leaves the others as they were`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list(Self.session(frontmost: Self.acme), browsers: [])

    // A repeat of the first.
    capture[isTabChecked: capture.tabs[3]] = true
    #expect(capture.checkedTabs == [0, 2, 3])

    capture[isTabChecked: capture.tabs[0]] = false
    #expect(capture.checkedTabs == [2, 3])
  }

  @MainActor @Test func `a tab Add Tab would refuse can't be checked`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list(Self.session(frontmost: Self.acme), browsers: [])

    capture[isTabChecked: capture.tabs[1]] = true

    #expect(capture.checkedTabs == [0, 2])
  }

  /// One Chrome window of `profile`, a tab for each page of example.com.
  private static func open(_ profile: String, _ pages: String...) -> OpenProfile {
    OpenProfile(
      browser: .chrome, profile: BrowserProfile(directory: profile, name: profile),
      tabs: pages.map { CapturedTab(title: $0, address: "https://example.com/\($0)") })
  }

  private static func session(_ profiles: OpenProfile..., frontmost: BrowserTarget? = acme)
    -> SessionTabs
  {
    SessionTabs(profiles: profiles, frontmost: frontmost)
  }

  @MainActor private static func picked(_ capture: SessionCapture) -> [String] {
    capture.pickedTabs.map(\.title)
  }

  @MainActor
  @Test func `a scan keeps the person's checks by app, whatever the order, and the layout choice`()
    async
  {
    let capture = SessionCapture(savingTo: nil)
    let finder = Self.captured("Finder", bundleIdentifier: "com.apple.finder")
    capture.list([Self.captured("Slack"), Self.captured("Notes"), finder])
    capture.list(SessionTabs(), browsers: [])
    capture[isAppChecked: Self.captured("Slack")] = false
    capture[isAppChecked: finder] = true
    capture.savesFrames = false

    // Notes has quit, Mail is new, and Slack's bundle comes back with a trailing slash.
    let slack = CapturedApp(
      url: URL(filePath: "/Applications/Slack.app/"), name: "Slack",
      window: .shown(title: "", frame: Self.frame(x: 0)))
    await capture.scan(
      readingApps: { [finder, Self.captured("Mail"), slack] }, readingTabs: { SessionTabs() })

    #expect(capture.checkedApps.map(\.name) == ["Finder", "Mail"])
    let saved = capture.workspace(named: "Acme").groups[0]
    #expect(Self.apps(saved).map(\.name) == ["Finder", "Mail"])
    #expect(Self.apps(saved).map(\.frame) == [nil, nil])
  }

  @MainActor
  @Test(arguments: [
    // The pages open after the scan, and the ones checked then: "plan" was unchecked, the repeated
    // "docs" had only its second copy checked, and "new" wasn't open before.
    (["docs", "plan"], ["docs"]),
    (["plan", "plan", "docs", "docs", "new"], ["docs", "new"]),
    (["new"], ["new"]),
  ])
  func `a scan keeps the person's checks by page, whatever its place or number of copies`(
    open: [String], checked: [String]
  ) {
    let capture = SessionCapture(savingTo: nil)
    capture.list(Self.session(Self.open("Default", "plan", "docs", "docs")), browsers: [])
    capture[isTabChecked: capture.tabs[0]] = false
    capture[isTabChecked: capture.tabs[1]] = false
    capture[isTabChecked: capture.tabs[2]] = true

    let tabs = open.map { CapturedTab(title: $0, address: "https://EXAMPLE.com/\($0)") }
    let chrome = OpenProfile(
      browser: .chrome, profile: BrowserProfile(directory: "Default", name: "Default"), tabs: tabs)
    capture.list(SessionTabs(profiles: [chrome], frontmost: Self.acme), browsers: [])

    #expect(Self.picked(capture) == checked)
  }

  @MainActor @Test func `a page left out stays out after a scan it wasn't open in`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list(Self.session(Self.open("Default", "plan", "docs")), browsers: [])
    capture[isTabChecked: capture.tabs[0]] = false

    capture.list(Self.session(Self.open("Default", "docs")), browsers: [])
    capture.list(Self.session(Self.open("Default", "plan", "docs")), browsers: [])

    #expect(Self.picked(capture) == ["docs"])
  }

  @MainActor @Test func `a row still on screen while the tabs are read again keeps its check`()
    async
  {
    let capture = SessionCapture(savingTo: nil)
    let session = Self.session(Self.open("Default", "plan", "docs"))
    capture.list(session, browsers: [])
    let row = Bindable(capture)[isTabChecked: capture.tabs[1]]
    row.wrappedValue = false

    await capture.scanTabs {
      #expect(capture.tabs.isEmpty)
      #expect(!row.wrappedValue)
      return session
    }

    #expect(Self.picked(capture) == ["plan"])
  }

  @MainActor @Test func `each profile has its own checks, for the same page too`() {
    let capture = SessionCapture(savingTo: nil)
    let session = Self.session(
      Self.open("Default", "plan", "docs"), Self.open("Profile 1", "plan"))
    capture.list(session, browsers: [])
    capture[isTabChecked: capture.tabs[0]] = false

    capture.profile = Self.contoso
    #expect(Self.picked(capture) == ["plan"])

    capture.list(session, browsers: [])
    #expect(capture.profile == Self.contoso)
    capture.profile = Self.acme
    #expect(Self.picked(capture) == ["docs"])
  }

  @MainActor @Test(arguments: [true, false])
  func `a tab checked or unchecked keeps its profile when another is in front at the next read`(
    isChecked: Bool
  ) {
    let capture = SessionCapture(savingTo: nil)
    let profiles = [Self.open("Default", "plan", "docs"), Self.open("Profile 1", "mail")]
    capture.list(SessionTabs(profiles: profiles, frontmost: Self.acme), browsers: [])
    capture[isTabChecked: capture.tabs[0]] = isChecked

    capture.list(SessionTabs(profiles: profiles, frontmost: Self.contoso), browsers: [])

    #expect(capture.profile == Self.acme)
    #expect(Self.picked(capture) == (isChecked ? ["plan", "docs"] : ["docs"]))
  }

  @MainActor @Test
  func `a picked profile that closes gives way to the frontmost one, None doesn't`() {
    let capture = SessionCapture(savingTo: nil)
    let both = Self.session(Self.open("Default", "plan"), Self.open("Profile 1", "docs"))
    capture.list(both, browsers: [])
    capture.profile = Self.contoso

    capture.list(Self.session(Self.open("Default", "plan")), browsers: [])
    #expect(capture.profile == Self.acme)

    capture.profile = nil
    capture.list(both, browsers: [])
    #expect(capture.profile == nil)
    #expect(capture.checkedTabs == [])
  }

  @MainActor @Test
  func `each destination has its own choices, and going back to one restores them`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list([Self.captured("Notes"), Self.captured("Slack")])
    capture.list(Self.session(frontmost: Self.contoso), browsers: [])
    capture[isAppChecked: Self.captured("Slack")] = false
    capture[isTabChecked: capture.tabs[0]] = false

    // Fixed to Acme, and it already has Docs.
    capture.savingTo = Self.saved
    #expect(capture.profile == Self.acme)
    #expect(Self.picked(capture) == ["Plan"])
    #expect(capture.checkedApps.map(\.name) == ["Notes", "Slack"])
    capture[isTabChecked: capture.tabs[0]] = false

    capture.savingTo = nil
    #expect(capture.profile == Self.contoso)
    #expect(Self.picked(capture) == [])
    #expect(capture.checkedApps.map(\.name) == ["Notes"])

    capture.savingTo = Self.saved
    #expect(Self.picked(capture) == [])
  }

  @MainActor @Test func `an added app stays through a scan, checked until it is unchecked`() async {
    let capture = SessionCapture(savingTo: nil)
    capture.list([Self.captured("Notes")])
    capture[isAppChecked: Self.captured("Notes")] = false
    let picked = ["Pages", "Notes", "Keynote"].map {
      AppItem(url: URL(filePath: "/Applications/\($0).app/"), name: $0)
    }

    capture.add(picked)
    #expect(capture.apps?.map(\.name) == ["Notes", "Pages", "Keynote"])
    #expect(capture.checkedApps.map(\.name) == ["Notes", "Pages", "Keynote"])

    // Pages now runs, so it is listed once.
    capture[isAppChecked: Self.captured("Keynote")] = false
    await capture.scanApps { [Self.captured("Mail"), Self.captured("Pages")] }
    #expect(capture.apps?.map(\.name) == ["Mail", "Pages", "Notes", "Keynote"])
    #expect(capture.checkedApps.map(\.name) == ["Mail", "Pages", "Notes"])
  }

  @MainActor @Test func `saving waits for the whole session and needs an app or a tab checked`() {
    let capture = SessionCapture(savingTo: nil)
    #expect(!capture.canSave)

    capture.list([Self.captured("Notes")])
    #expect(!capture.canSave)

    capture.list(SessionTabs(), browsers: [])
    #expect(capture.canSave)

    capture[isAppChecked: Self.captured("Notes")] = false
    #expect(!capture.canSave)

    capture.list(Self.session(frontmost: Self.acme), browsers: [])
    #expect(capture.canSave)
  }

  @MainActor @Test func `a new workspace holds the checked apps and tabs in the picked profile`() {
    let capture = SessionCapture(savingTo: nil)
    capture.list([
      Self.captured("Notes", .shown(title: "", frame: Self.frame(x: 0))), Self.captured("Slack"),
    ])
    capture.list(Self.session(frontmost: Self.acme), browsers: [])
    capture[isAppChecked: Self.captured("Slack")] = false
    capture[isTabChecked: capture.tabs[0]] = false
    capture.savesFrames = false

    let workspace = capture.workspace(named: "Globex")

    #expect(workspace.name == "Globex")
    #expect(workspace.browserProfile == Self.acme)
    #expect(Self.apps(workspace.groups[0]).map(\.name) == ["Notes"])
    #expect(Self.apps(workspace.groups[0]).map(\.frame) == [nil])
    #expect(Self.tabs(workspace.groups[0]).map(\.title) == ["Docs"])
  }
}
