import Foundation
import Testing

@testable import Slashie

/// Records what an open would do outside Slashie, and does none of it.
@MainActor private final class RecordedEffects {
  var launched: [LaunchPlan] = []
  /// What macOS would report later, one per launch.
  var reportFailure: [(Item.ID, String) -> Void] = []
  var left: [SwitchBehavior] = []
}

@MainActor struct HubTests {
  let hub: Hub
  private let effects = RecordedEffects()

  init() {
    hub = Hub(
      store: WorkspaceStore(
        fileURL: FileManager.default.temporaryDirectory
          .appending(path: UUID().uuidString).appending(path: "workspaces.json")),
      settings: AppSettings(
        fileURL: FileManager.default.temporaryDirectory
          .appending(path: UUID().uuidString).appending(path: "settings.json"),
        workspaces: []),
      effects: Hub.OpenEffects(
        detectBrowsers: {
          let work = BrowserProfile(directory: "Default", name: "Work")
          return ([.chrome], [DetectedBrowser(browser: .chrome, profiles: .success([work]))])
        },
        launch: { [effects] in
          effects.launched.append($0)
          effects.reportFailure.append($1)
        },
        leaveOthers: { [effects] behavior, _, _, _ in effects.left.append(behavior) }))
    for name in ["Acme", "Globex", "Initech"] {
      hub.add(Workspace(name: name, icon: "briefcase"))
    }
  }

  @Test(arguments: [("Globex", "Initech"), ("Initech", "Globex"), ("Acme", "Globex")])
  func `deleting selects the next workspace, or the last`(deleted: String, selected: String) throws
  {
    let workspace = try #require(hub.store.workspaces.first { $0.name == deleted })
    hub.selection = workspace.id

    hub.delete(workspace)

    #expect(hub.selectedWorkspace?.name == selected)
  }

  @Test func `deleting the only workspace clears the selection`() throws {
    for workspace in hub.store.workspaces.dropLast() { hub.delete(workspace) }

    hub.delete(try #require(hub.store.workspaces.first))

    #expect(hub.selection == nil)
  }

  @Test func `deleting another workspace keeps the selection`() throws {
    let selected = try #require(hub.store.workspaces.last)
    hub.selection = selected.id

    hub.delete(try #require(hub.store.workspaces.first))

    #expect(hub.selection == selected.id)
  }

  @Test(arguments: [
    ("Globex", -1, "Acme"), ("Globex", 1, "Initech"), ("Acme", -1, "Acme"),
    ("Initech", 1, "Initech"),
  ])
  func `moving the selection steps to the adjacent workspace and stops at the ends`(
    from: String, offset: Int, selected: String
  ) throws {
    hub.selection = try #require(hub.store.workspaces.first { $0.name == from }).id

    hub.moveSelection(by: offset)

    #expect(hub.selectedWorkspace?.name == selected)
  }

  @Test func `moving the selection with none selects the first workspace`() {
    hub.selection = nil

    hub.moveSelection(by: 3)

    #expect(hub.selectedWorkspace?.name == "Acme")
  }

  @Test func `editing a workspace selects it and shows its editor`() throws {
    let acme = try #require(hub.store.workspaces.first)

    #expect(hub.edit(acme.id))

    #expect(hub.selection == acme.id)
    #expect(hub.isEditing)
  }

  @Test func `a refused typed name stops editing another workspace`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.edit(initech.id)
    hub.nameDraft = "acme"

    #expect(!hub.edit(try #require(hub.store.workspaces.first).id))

    #expect(hub.selection == initech.id)
    #expect(hub.nameDraft == "acme")
  }

  @Test func `going back to the grid saves the typed name and keeps the workspace selected`()
    throws
  {
    let initech = try #require(hub.selectedWorkspace)
    hub.edit(initech.id)
    hub.nameDraft = "Hooli"

    hub.showAllWorkspaces()

    #expect(!hub.isEditing)
    #expect(hub.selection == initech.id)
    #expect(hub.selectedWorkspace?.name == "Hooli")
  }

  @Test func `a refused typed name keeps the editor`() throws {
    hub.edit(try #require(hub.selection))
    hub.nameDraft = "acme"

    hub.showAllWorkspaces()

    #expect(hub.isEditing)
    #expect(hub.nameError == .duplicate)
  }

  @Test(arguments: [("Hooli", "Hooli"), ("", "Initech")])
  func `closing the window saves or drops the typed name and returns to the grid`(
    typed: String, saved: String
  ) throws {
    hub.edit(try #require(hub.selection))
    hub.nameDraft = typed

    hub.windowClosed()

    #expect(!hub.isEditing)
    #expect(hub.selectedWorkspace?.name == saved)
    #expect(hub.nameError == nil)
  }

  @Test func `deleting the edited workspace returns to the grid`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.edit(initech.id)

    hub.delete(initech)

    #expect(!hub.isEditing)
    #expect(hub.selectedWorkspace?.name == "Globex")
  }

  @Test func `a tab sheet, group dialog or group name asked for on the grid shows the editor`()
    throws
  {
    let group = try #require(hub.selectedWorkspace?.groups[0])

    hub.addingTabTo = group.id
    #expect(hub.isEditing)
    hub.addingTabTo = nil
    hub.showAllWorkspaces()

    hub.addGroup()
    #expect(hub.isEditing)
    hub.showAllWorkspaces()

    hub.pendingGroupDeletion = group
    #expect(hub.isEditing)
  }

  @Test(arguments: [
    (false, true, false, true, false), (false, false, false, false, false),
    (true, true, false, false, true), (false, true, true, false, false),
    (true, true, true, false, false),
  ])
  func `Edit Workspace works on the grid with a selection, Show All Workspaces in the editor`(
    editing: Bool, selected: Bool, presenting: Bool, canEdit: Bool, canShowAll: Bool
  ) throws {
    if editing { hub.edit(try #require(hub.selection)) }
    if !selected { hub.selection = nil }
    if presenting { hub.addingTabTo = UUID() }

    #expect(hub.canEditWorkspace == canEdit)
    #expect(hub.canShowAllWorkspaces == canShowAll)
  }

  @Test func `a typed name is saved before a duplicate and before selecting another workspace`()
    throws
  {
    let initech = try #require(hub.selectedWorkspace)
    hub.nameDraft = "Hooli"

    hub.duplicate(initech)
    #expect(hub.selectedWorkspace?.name == "Hooli copy")

    hub.nameDraft = "Pied Piper"
    hub.selection = initech.id
    #expect(hub.store.workspaces.map(\.name) == ["Acme", "Globex", "Hooli", "Pied Piper"])
    #expect(hub.nameDraft == "Hooli")
  }

  @Test func `a refused typed name stops a duplicate and stays in the name field`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.nameDraft = "acme"

    hub.duplicate(initech)

    #expect(hub.store.workspaces.map(\.name) == ["Acme", "Globex", "Initech"])
    #expect(hub.selection == initech.id)
    #expect(hub.nameDraft == "acme")
    #expect(hub.nameError == .duplicate)
  }

  @Test func `a refused typed name stops selecting another workspace, deleting and creating one`()
    throws
  {
    let initech = try #require(hub.selectedWorkspace)
    let acme = try #require(hub.store.workspaces.first)
    hub.nameDraft = "acme"

    hub.select(acme.id)
    hub.moveSelection(by: -1)
    hub.requestDeletion(of: acme)
    hub.requestNewWorkspace()

    #expect(hub.selection == initech.id)
    #expect(hub.pendingDeletion == nil)
    #expect(!hub.isCreatingWorkspace)
    #expect(hub.nameDraft == "acme")
    #expect(hub.nameError == .duplicate)
  }

  @Test func `a refused name with a line break stays in the name field on one line`() {
    hub.nameDraft = "\tACME \r\n"

    hub.commitName()

    #expect(hub.nameDraft == "ACME")
    #expect(hub.nameError == .duplicate)

    // The field writes its text back after a commit on blur.
    hub.nameDraft = "ACME"
    #expect(hub.nameError == .duplicate)
    hub.nameDraft = "\tACME \r\n"
    #expect(hub.nameError == .duplicate)

    hub.nameDraft = "ACMEx"
    #expect(hub.nameError == nil)
  }

  @Test(arguments: ["Hooli", "Initech"])
  func `a commit that saves or keeps the name drops the last refusal`(committed: String) {
    hub.nameDraft = "acme"
    hub.commitName()
    hub.nameDraft = committed
    hub.commitName()

    hub.nameDraft = "acme"

    #expect(hub.nameError == nil)
  }

  @Test func `reverting a refused name restores the stored name and lets the selection move`()
    throws
  {
    let acme = try #require(hub.store.workspaces.first)
    hub.nameDraft = "acme"
    hub.commitName()

    hub.revertName()
    #expect(hub.nameDraft == "Initech")
    #expect(hub.nameError == nil)

    hub.select(acme.id)
    #expect(hub.selection == acme.id)
  }

  @Test func `a name refused earlier and valid now is saved before a duplicate`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.nameDraft = "acme"
    hub.commitName()
    hub.delete(try #require(hub.store.workspaces.first))

    hub.duplicate(initech)

    #expect(hub.store.workspaces.map(\.name) == ["Globex", "acme", "acme copy"])
  }

  @Test(
    arguments: [
      ("acme", "Acme", nil), ("acme", "Globex", .duplicate), ("", "Acme", .empty),
    ] as [(String, String, Workspace.NameError?)])
  func `a refused name's error stays only while the name is still refused`(
    typed: String, deleted: String, error: Workspace.NameError?
  ) throws {
    hub.nameDraft = typed
    hub.commitName()

    hub.delete(try #require(hub.store.workspaces.first { $0.name == deleted }))

    #expect(hub.nameError == error)
  }

  @Test func `asking to delete saves a typed name first`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.nameDraft = "Hooli"

    hub.requestDeletion(of: initech)

    #expect(hub.pendingDeletion?.name == "Hooli")
  }

  @Test func `forgetting a layout clears every app's frame in every group and keeps the items`()
    throws
  {
    let frame = WindowFrame(
      display: TargetDisplay(id: UUID(), name: "Studio Display"),
      displaySize: .init(width: 2560, height: 1440), x: 0, y: 25, width: 1280, height: 1390)
    let app = { (name: String) in
      Item(
        kind: .app(
          AppItem(url: URL(filePath: "/Applications/\(name).app"), name: name, frame: frame)))
    }
    var initech = try #require(hub.selectedWorkspace)
    initech.groups = [
      LaunchGroup(items: [app("Slack")]), LaunchGroup(name: "Evening", items: [app("Notes")]),
    ]
    hub.binding(for: initech).wrappedValue = initech

    hub.requestLayoutForget(of: initech)
    hub.forgetWindowLayout(of: try #require(hub.pendingLayoutForget))

    let apps = try #require(hub.selectedWorkspace).apps
    #expect(apps.map(\.app.name) == ["Slack", "Notes"])
    #expect(apps.allSatisfy { $0.app.frame == nil })
  }

  @Test func `a workspace's layout counts as saving only while its frames are read`() async throws {
    var initech = try #require(hub.selectedWorkspace)
    initech.groups = [
      LaunchGroup(items: [
        Item(
          kind: .app(AppItem(url: URL(filePath: "/nonexistent/Missing.app"), name: "Missing")))
      ])
    ]
    hub.binding(for: initech).wrappedValue = initech

    hub.saveWindowLayout(of: initech)
    #expect(hub.savingLayouts == [initech.id])

    while hub.layoutSave == nil { await Task.yield() }
    #expect(hub.savingLayouts.isEmpty)
  }

  @Test func `a second save while the first reads frames starts no second save`() async throws {
    let missing = { (name: String) in
      Item(kind: .app(AppItem(url: URL(filePath: "/nonexistent/\(name).app"), name: name)))
    }
    var initech = try #require(hub.selectedWorkspace)
    initech.groups = [LaunchGroup(items: [missing("One")])]
    hub.binding(for: initech).wrappedValue = initech
    hub.saveWindowLayout(of: initech)
    // A second save would count both missing apps, so its report tells it from the first.
    initech.groups = [LaunchGroup(items: [missing("One"), missing("Two")])]
    hub.binding(for: initech).wrappedValue = initech

    hub.saveWindowLayout(of: initech)

    while hub.layoutSave == nil { await Task.yield() }
    try await Task.sleep(for: .milliseconds(100))
    #expect(hub.layoutSave?.notRunning == 1)
  }

  @Test func `asking for a new workspace while a sheet is up does nothing`() {
    hub.addingTabTo = UUID()

    hub.requestNewWorkspace()

    #expect(!hub.isCreatingWorkspace)
  }

  @Test func `asking for a new workspace saves a typed name first`() {
    hub.nameDraft = "Hooli"

    hub.requestNewWorkspace()

    #expect(hub.isCreatingWorkspace)
    #expect(hub.selectedWorkspace?.name == "Hooli")
  }

  @Test func `creating a workspace opens its editor`() {
    hub.create(Workspace(name: "Hooli", icon: "briefcase"))

    #expect(hub.selectedWorkspace?.name == "Hooli")
    #expect(hub.isEditing)
  }

  @Test func `a second group goes to the end with its name to type, and opens nothing`() throws {
    hub.addGroup()

    let workspace = try #require(hub.selectedWorkspace)
    #expect(workspace.groups.map(\.name) == ["Main", "Group 2"])
    #expect(hub.groupNameToFocus == workspace.groups[1].id)
    #expect(hub.isEditing)
    #expect(hub.toast == nil)
    #expect(effects.launched.isEmpty)
  }

  @Test func `deleting a group asks first only when it has items`() throws {
    hub.addGroup()
    hub.addGroup()
    let groups = try #require(hub.selectedWorkspace?.groups)
    #expect(hub.groupNameToFocus == groups[2].id)
    hub.binding(for: try #require(hub.selectedWorkspace)).wrappedValue.add(
      [Item(kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))],
      to: groups[1].id)

    hub.requestGroupDeletion(groups[2])
    hub.requestGroupDeletion(try #require(hub.selectedWorkspace?.groups[1]))

    #expect(hub.selectedWorkspace?.groups.map(\.name) == ["Main", "Group 2"])
    #expect(hub.pendingGroupDeletion?.id == groups[1].id)
  }

  @Test func `a sheet or dialog acts on the workspace it was opened for, not the selected one`()
    throws
  {
    let acme = try #require(hub.store.workspaces.first)
    let app = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Mail.app"), name: "Mail")))
    let tab = Item(
      kind: .tab(TabItem(title: "Docs", url: try #require(URL(string: "https://example.com")))))
    hub.add([app], to: acme.groups[0].id)
    hub.edit(acme.id)
    hub.addGroup()
    let added = try #require(hub.store.workspaces[0].groups.last)
    hub.select(hub.store.workspaces[1].id)
    let others = Array(hub.store.workspaces.dropFirst())

    hub.add([tab], to: added.id)
    hub.saveApp(
      AppItem(url: URL(filePath: "/Applications/Mail.app"), name: "Mail", note: "Inbox"),
      to: app.id)

    #expect(hub.store.workspaces[0].groups[1].items == [tab])
    #expect(hub.store.workspaces[0].apps.map(\.app.note) == ["Inbox"])
    #expect(hub.heir(of: added.id)?.id == acme.groups[0].id)

    hub.deleteGroup(added.id)

    #expect(hub.store.workspaces[0].groups.map(\.id) == [acme.groups[0].id])
    #expect(hub.store.workspaces[0].items.map(\.id) == [app.id, tab.id])
    #expect(Array(hub.store.workspaces.dropFirst()) == others)
  }

  @Test func `a typed group name is saved only once committed, tidied`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.addGroup()
    hub.groupNameDraft = (try #require(hub.selectedWorkspace?.groups[1].id), " Morning\nOps ")

    #expect(hub.selectedWorkspace?.groups.map(\.name) == ["Main", "Group 2"])
    hub.select(try #require(hub.store.workspaces.first).id)

    #expect(
      hub.store.workspaces.first { $0.id == initech.id }?.groups.map(\.name) == [
        "Main", "Morning Ops",
      ])
  }

  @Test func `a duplicate carries the group name being typed`() throws {
    hub.addGroup()
    hub.groupNameDraft = (try #require(hub.selectedWorkspace?.groups[1].id), "Dup draft")

    hub.duplicate(try #require(hub.selectedWorkspace))

    #expect(hub.selectedWorkspace?.groups.map(\.name) == ["Main", "Dup draft"])
  }

  @Test(arguments: [
    ([], "Opening \u{2068}*Draft* Plan_v2 [beta]\u{2069} · 1 app, 2 tabs"),
    (["tab"], "Opening \u{2068}*Draft* Plan_v2 [beta]\u{2069} · 1 app, 1 tab · 1 item failed"),
    (
      ["app", "tab", "tab2"],
      "Couldn’t open \u{2068}*Draft* Plan_v2 [beta]\u{2069} · 3 items failed"
    ),
  ])
  func `the open toast shows the workspace name as typed`(failed: [String], expected: String) {
    let ids = ["app": UUID(), "tab": UUID(), "tab2": UUID()]
    let toast = Hub.OpenToast(
      workspace: "*Draft* Plan_v2 [beta]", apps: [ids["app"]!], tabs: [ids["tab"]!, ids["tab2"]!],
      failed: Set(failed.map { ids[$0]! }))

    #expect(String(toast.message.characters) == expected)
  }

  @Test
  func `a failure counted after the hub's toast corner is covered moves the toast to the panel`()
    throws
  {
    // The corner reads as covered once a toast shows: the open's first check finds it in view, and
    // the check for its planned failure finds it covered.
    var opened: Hub?
    var shown: Hub.OpenToast?
    let hub = Hub(
      store: WorkspaceStore(
        fileURL: FileManager.default.temporaryDirectory
          .appending(path: UUID().uuidString).appending(path: "workspaces.json")),
      settings: AppSettings(
        fileURL: FileManager.default.temporaryDirectory
          .appending(path: UUID().uuidString).appending(path: "settings.json"),
        workspaces: []),
      toastFloats: { _ in
        shown = opened?.toast
        return shown != nil
      })
    opened = hub
    let gone = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/Gone.app"), name: "Gone")))
    hub.add(Workspace(name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [gone])]))

    hub.open(try #require(hub.selectedWorkspace))

    #expect(shown?.floats == false)
    #expect(hub.toast?.id == shown?.id)
    #expect(hub.toast?.floats == true)
    #expect(hub.toast?.failed.count == 1)
  }

  private nonisolated static func gone(_ name: String) -> Item {
    Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/\(name).app"), name: name)))
  }

  /// An app that is on every Mac, so it plans to launch; `effects` never launches it.
  private nonisolated static func installed() -> Item {
    Item(
      kind: .app(
        AppItem(url: URL(filePath: "/System/Applications/Calculator.app"), name: "Calculator")))
  }

  private nonisolated static func tab(_ page: String = "board") -> Item {
    Item(kind: .tab(TabItem(title: page, url: URL(string: "https://example.com/\(page)")!)))
  }

  /// Adds a workspace that quits the others, with one group per list of items.
  private func addHooli(_ groups: [Item]..., profile: BrowserTarget? = nil) throws -> Workspace {
    hub.add(
      Workspace(
        name: "Hooli", icon: "briefcase",
        groups: groups.enumerated().map { LaunchGroup(name: "Group \($0 + 1)", items: $1) },
        browserProfile: profile, switchBehavior: .quit))
    return try #require(hub.selectedWorkspace)
  }

  enum Entry: CaseIterable {
    /// The hub, the menu bar popover and the quick switcher.
    case open
    case hotkey, link, intent
  }

  private func open(_ workspace: Workspace, from entry: Entry) throws {
    switch entry {
    case .open: hub.open(workspace)
    case .hotkey: hub.hotkeys.onPress(.workspace(workspace.id))
    case .link: hub.openLink(try #require(URL(string: "slashie://open/\(workspace.name)"))) {}
    case .intent: hub.openFromLauncher(workspace.id)
    }
  }

  @Test(arguments: Entry.allCases, [true, false])
  func `an open that can launch nothing keeps the active workspace and leaves the others alone`(
    entry: Entry, hasActive: Bool
  ) throws {
    let active = hasActive ? hub.store.workspaces.first?.id : nil
    hub.activeWorkspace = active
    let tab = Self.tab()
    let hooli = try addHooli([tab])

    try open(hooli, from: entry)

    #expect(hub.activeWorkspace == active)
    #expect(effects.launched.isEmpty)
    #expect(effects.left.isEmpty)
    #expect(hub.failures(in: hooli) == [tab.id: LaunchPlan.missingProfileMessage])
    #expect(hub.toast?.failed == [tab.id])
  }

  @Test(
    arguments: [
      ([gone("Gone")], nil),
      ([tab()], .chromium(.chrome, profileDirectory: "Profile 9")),
      ([tab()], .chromium(.edge, profileDirectory: "Default")),
    ] as [([Item], BrowserTarget?)])
  func `a missing app and an unavailable profile are known before anything changes`(
    items: [Item], profile: BrowserTarget?
  ) throws {
    let hooli = try addHooli(items, profile: profile)

    hub.open(hooli)

    #expect(hub.activeWorkspace == nil)
    #expect(effects.launched.isEmpty)
    #expect(effects.left.isEmpty)
    #expect(hub.failures(in: hooli).count == 1)
  }

  @Test(arguments: Entry.allCases)
  func `with one item to launch an open goes ahead, and reports the rest`(entry: Entry) throws {
    let app = Self.installed()
    let tab = Self.tab()
    let hooli = try addHooli([app, tab])

    try open(hooli, from: entry)

    #expect(hub.activeWorkspace == hooli.id)
    #expect(effects.launched.map { $0.apps.map(\.item) } == [[app.id]])
    #expect(effects.left == [.quit])
    #expect(Set(hub.failures(in: hooli).keys) == [tab.id])
  }

  @Test func `a launch group never leaves the others, and a failed one keeps the active workspace`()
    throws
  {
    let hooli = try addHooli([Self.gone("Gone")], [Self.installed()])

    hub.open(hooli, group: hooli.groups[0].id)
    #expect(hub.activeWorkspace == nil)

    hub.open(hooli, group: hooli.groups[1].id)
    #expect(hub.activeWorkspace == hooli.id)
    #expect(hub.toast?.workspace == "Hooli › Group 2")
    #expect(effects.left.isEmpty)
  }

  @Test func `picking a profile clears the tabs' failures, and the retry opens them`() throws {
    let hooli = try addHooli([Self.tab()])
    hub.open(hooli)

    hub.binding(for: hooli).wrappedValue.browserProfile = .chromium(
      .chrome, profileDirectory: "Default")
    let fixed = try #require(hub.selectedWorkspace)
    #expect(hub.failures(in: fixed) == [:])
    hub.open(fixed)

    #expect(hub.activeWorkspace == hooli.id)
    #expect(effects.launched.map(\.tabs.count) == [1])
    #expect(effects.left == [.quit])
  }

  private enum Newer { case none, workspace, group, otherWorkspace }

  @Test(
    arguments: [
      (.none, ["First", "Second"]),
      (.workspace, []),
      // Only the second group's items are tried again.
      (.group, ["First"]),
      (.otherWorkspace, ["First", "Second"]),
    ] as [(Newer, [String])])
  private func `a late failure marks its item unless a newer open tried the item again`(
    newer: Newer, marked: [String]
  ) throws {
    let other = try #require(hub.store.workspaces.first)
    let first = Self.installed()
    let second = Self.installed()
    let hooli = try addHooli([first], [second])
    hub.open(hooli)
    // Failures arrive up to 10 s per group late, long after the 3 s toast is gone.
    hub.toast = nil
    switch newer {
    case .none: break
    case .workspace: hub.open(hooli)
    case .group: hub.open(hooli, group: hooli.groups[1].id)
    case .otherWorkspace: hub.open(other)
    }

    for item in [first, second] { effects.reportFailure[0](item.id, "late") }

    let ids = ["First": first.id, "Second": second.id]
    #expect(Set(hub.failures(in: hooli).keys) == Set(marked.compactMap { ids[$0] }))
  }

  @Test func `launching a group keeps another group's failures and clears its own`() throws {
    let first = Self.installed()
    let second = Self.installed()
    let hooli = try addHooli([first], [second])
    hub.open(hooli)
    for item in [first, second] { effects.reportFailure[0](item.id, "late") }

    hub.open(hooli, group: hooli.groups[1].id)
    #expect(Set(hub.failures(in: hooli).keys) == [first.id])

    hub.open(hooli)
    #expect(hub.failures(in: hooli) == [:])
  }

  @Test func `Review shows the first thing left out, in the editor's order, and opens nothing`()
    throws
  {
    let app = Self.installed()
    let tabs = [Self.tab("board"), Self.tab("docs")]
    let hooli = try addHooli(
      [tabs[0], app], [tabs[1]], profile: .chromium(.chrome, profileDirectory: "Default"))
    hub.open(hooli)
    let report = effects.reportFailure[0]
    hub.toast = nil
    // The second group's tabs fail long after the toast, with another workspace selected.
    hub.showAllWorkspaces()
    hub.selection = hub.store.workspaces.first?.id
    report(tabs[1].id, "late")

    hub.review(hooli.id)
    #expect(hub.selection == hooli.id)
    #expect(hub.isEditing)
    #expect(hub.reveal == .item(tabs[1].id))

    // The editor lists a group's apps before its tabs.
    report(tabs[0].id, "late")
    report(app.id, "late")
    hub.review(hooli.id)
    #expect(hub.reveal == .item(app.id))
    #expect(effects.launched.count == 1)
  }

  @Test(
    arguments: [nil, .chromium(.chrome, profileDirectory: "Profile 9")] as [BrowserTarget?])
  func `Review shows the Browser Profile setting for tabs left out for want of one`(
    profile: BrowserTarget?
  ) throws {
    let hooli = try addHooli([Self.tab(), Self.installed()], profile: profile)
    hub.open(hooli)

    hub.review(hooli.id)

    #expect(hub.reveal == .setting(.browserProfile))
  }

  @Test func `a failure goes once its item is turned off, changed or removed`() throws {
    let items = [Self.installed(), Self.installed(), Self.installed(), Self.installed()]
    let hooli = try addHooli(items)
    hub.open(hooli)
    for item in items { effects.reportFailure[0](item.id, "late") }

    var edited = hooli
    edited.updateItem(items[0].id) { $0.isEnabled = false }
    edited.updateItem(items[1].id) {
      $0.kind = .app(
        AppItem(
          url: URL(filePath: "/System/Applications/Calculator.app"), name: "Calculator",
          opens: [URL(filePath: "/tmp/Ledger.xlsx")]))
    }
    edited.groups[0].items.remove(at: 2)

    #expect(Set(hub.failures(in: edited).keys) == [items[3].id])
  }

  @Test func `new workspaces take ⌃⌥⌘1 to ⌃⌥⌘9 in order, and the tenth none`() {
    for number in 4...10 { hub.add(Workspace(name: "Workspace \(number)", icon: "briefcase")) }

    #expect(
      hub.store.workspaces.map { $0.hotkey?.description }
        == (1...9).map { "⌃⌥⌘\($0)" } + [nil])
  }

  @Test func `a new workspace takes the lowest default no workspace holds`() throws {
    hub.delete(try #require(hub.store.workspaces.first { $0.name == "Globex" }))

    hub.add(Workspace(name: "Hooli", icon: "briefcase"))

    #expect(hub.selectedWorkspace?.hotkey == Hotkey.defaults[1])
  }

  @Test func `a combo another workspace holds is refused and the old binding stays`() throws {
    let globex = try #require(hub.store.workspaces.first { $0.name == "Globex" })

    #expect(
      hub.setHotkey(Hotkey.defaults[0], for: .workspace(globex.id)) == .usedBy(workspace: "Acme"))
    #expect(hub.store.workspaces.map(\.hotkey) == Array(Hotkey.defaults.prefix(3)))
  }

  @Test func `a cleared hotkey frees its combo for another workspace`() throws {
    let acme = try #require(hub.store.workspaces.first)
    let globex = try #require(hub.store.workspaces.first { $0.name == "Globex" })

    #expect(hub.setHotkey(nil, for: .workspace(acme.id)) == nil)
    #expect(hub.setHotkey(Hotkey.defaults[0], for: .workspace(globex.id)) == nil)

    #expect(hub.store.workspaces.map(\.hotkey) == [nil, Hotkey.defaults[0], Hotkey.defaults[2]])
  }

  @Test func `a workspace and the quick switcher refuse each other's combo`() throws {
    let acme = try #require(hub.store.workspaces.first)

    #expect(hub.setHotkey(.quickSwitcherDefault, for: .workspace(acme.id)) == .usedByQuickSwitcher)
    #expect(hub.setHotkey(Hotkey.defaults[0], for: .quickSwitcher) == .usedBy(workspace: "Acme"))

    #expect(hub.store.workspaces.first?.hotkey == Hotkey.defaults[0])
    #expect(hub.settings.quickSwitcherHotkey == .quickSwitcherDefault)
  }

  @Test func `a new workspace skips a default the quick switcher holds`() throws {
    let acme = try #require(hub.store.workspaces.first)
    #expect(hub.setHotkey(nil, for: .workspace(acme.id)) == nil)
    #expect(hub.setHotkey(Hotkey.defaults[0], for: .quickSwitcher) == nil)

    hub.add(Workspace(name: "Hooli", icon: "briefcase"))

    #expect(hub.selectedWorkspace?.hotkey == Hotkey.defaults[3])
  }

  @Test func `a cleared quick switcher hotkey frees its combo for a workspace`() throws {
    let acme = try #require(hub.store.workspaces.first)

    #expect(hub.setHotkey(nil, for: .quickSwitcher) == nil)
    #expect(hub.setHotkey(.quickSwitcherDefault, for: .workspace(acme.id)) == nil)

    #expect(hub.settings.quickSwitcherHotkey == nil)
    #expect(hub.store.workspaces.first?.hotkey == .quickSwitcherDefault)
  }

  // Without the isolates, the bidi algorithm pulls " · 1" into the name's right-to-left run.
  @Test func `the open toast isolates a right-to-left name from the counts`() {
    let toast = Hub.OpenToast(workspace: "🚀 Launch שלום עולם مرحبا 👩‍💻", apps: [UUID()], tabs: [])

    #expect(
      String(toast.message.characters)
        == "Opening \u{2068}🚀 Launch שלום עולם مرحبا 👩‍💻\u{2069} · 1 app, 0 tabs")
  }

  @Test(arguments: [
    ("\u{2069}שלום 9\u{2066}", "\u{2068}שלום 9\u{2066}\u{2069}\u{2069}"),
    ("שלום \u{2066}C++\u{2069} עולם", "\u{2068}שלום \u{2066}C++\u{2069} עולם\u{2069}"),
  ])
  func `the open toast balances a name's own isolate marks, so they can't end its run early`(
    name: String, isolated: String
  ) {
    let toast = Hub.OpenToast(workspace: name, apps: [UUID()], tabs: [])

    #expect(String(toast.message.characters) == "Opening \(isolated) · 1 app, 0 tabs")
  }

  @Test func `a link opens the workspace it names, without showing the hub`() throws {
    _ = try addHooli([Self.installed()])
    var showsHub = false

    hub.openLink(try #require(URL(string: "slashie://open/hooli"))) { showsHub = true }

    #expect(!showsHub)
    #expect(hub.activeWorkspace == hub.store.workspaces.last?.id)
    #expect(hub.toast?.workspace == "Hooli")
  }

  @Test func `opening a workspace ends Slashie's claim on the front`() throws {
    DockIcon.lastBroughtForward = .now

    hub.open(try addHooli([Self.installed()]))

    #expect(DockIcon.lastBroughtForward == .distantPast)
  }

  @Test func `a link leaves a name still being typed unsaved, and in the field`() throws {
    let gone = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/Gone.app"), name: "Gone")))
    hub.add(Workspace(name: "Hooli", icon: "briefcase", groups: [LaunchGroup(items: [gone])]))
    hub.selection = hub.store.workspaces.first?.id
    hub.nameDraft = "Acme Renamed"

    hub.openLink(try #require(URL(string: "slashie://open/Hooli"))) {}

    #expect(hub.toast?.workspace == "Hooli")
    #expect(hub.store.workspaces.first?.name == "Acme")
    #expect(hub.nameDraft == "Acme Renamed")
  }

  @Test func `a link naming no workspace shows the hub and says so`() throws {
    var showsHub = false

    hub.openLink(try #require(URL(string: "slashie://open/Hooli"))) { showsHub = true }

    #expect(showsHub)
    #expect(hub.activeWorkspace == nil)
    #expect(
      hub.toast.map { String($0.message.characters) }
        == "No workspace named “\u{2068}Hooli\u{2069}”")
  }

  @Test func `a link to a workspace with nothing to open opens nothing`() throws {
    var showsHub = false

    hub.openLink(try #require(URL(string: "slashie://open/Acme"))) { showsHub = true }

    #expect(!showsHub)
    #expect(hub.activeWorkspace == nil)
    #expect(hub.toast == nil)
  }
}
