import Foundation
import Testing

@testable import Slashie

@MainActor struct HubTests {
  let hub = Hub(
    store: WorkspaceStore(
      fileURL: FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString).appending(path: "workspaces.json")),
    settings: AppSettings(
      fileURL: FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString).appending(path: "settings.json"),
      workspaces: []))

  init() {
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

  @Test
  func `launching a group opens only its items and clears only its marks; opening all clears all`()
    throws
  {
    // Apps that aren't there fail while planning, so nothing launches.
    func gone(_ name: String) -> Item {
      Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/\(name).app"), name: name)))
    }
    let first = gone("First")
    var fixed = gone("Fixed")
    fixed.isEnabled = false
    let second = gone("Second")
    hub.add(
      Workspace(
        name: "Hooli", icon: "briefcase",
        groups: [
          LaunchGroup(name: "Main", items: [first]),
          LaunchGroup(name: "Morning Ops", items: [fixed, second]),
        ]))
    let workspace = try #require(hub.selectedWorkspace)
    hub.openFailures = [first.id: "old", fixed.id: "old"]

    hub.open(workspace, group: workspace.groups[1].id)

    #expect(hub.toast?.workspace == "Hooli › Morning Ops")
    #expect(hub.toast?.apps == [second.id])
    #expect(hub.openFailures.keys.sorted() == [first.id, second.id].sorted())
    #expect(hub.openFailures[first.id] == "old")
    #expect(hub.activeWorkspace == workspace.id)

    hub.openFailures[fixed.id] = "old"
    hub.open(workspace)

    #expect(hub.toast?.workspace == "Hooli")
    #expect(hub.openFailures.keys.sorted() == [first.id, second.id].sorted())
  }

  @Test(
    arguments: [
      (nil, nil, ["First", "Second"]),
      ("Hooli", nil, []),
      ("Hooli", "Morning Ops", ["First"]),
      ("Acme", nil, []),
    ] as [(String?, String?, [String])])
  func `a late failure marks its item unless a newer open cleared that item's mark`(
    newer: String?, group: String?, marked: [String]
  ) throws {
    // Disabled, so nothing launches and only the failures the test reports land.
    func disabled(_ name: String) -> Item {
      var item = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/\(name).app"), name: name)))
      item.isEnabled = false
      return item
    }
    let first = disabled("First")
    let second = disabled("Second")
    hub.add(
      Workspace(
        name: "Hooli", icon: "briefcase",
        groups: [
          LaunchGroup(name: "Main", items: [first]),
          LaunchGroup(name: "Morning Ops", items: [second]),
        ]))
    hub.open(try #require(hub.selectedWorkspace))
    let older = try #require(hub.toast).id
    // Tab failures arrive up to 10 s per group late, long after the 3 s toast is gone.
    hub.toast = nil
    if let newer {
      let workspace = try #require(hub.store.workspaces.first { $0.name == newer })
      hub.open(workspace, group: workspace.groups.first { $0.name == group }?.id)
    }

    for item in [first, second] { hub.recordOpenFailure(item.id, "late", from: older) }

    let ids = ["First": first.id, "Second": second.id]
    #expect(Set(hub.openFailures.keys) == Set(marked.compactMap { ids[$0] }))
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
    let gone = Item(kind: .app(AppItem(url: URL(filePath: "/nowhere/Gone.app"), name: "Gone")))
    hub.add(Workspace(name: "Hooli", icon: "briefcase", groups: [LaunchGroup(items: [gone])]))
    var showsHub = false

    hub.openLink(try #require(URL(string: "slashie://open/hooli"))) { showsHub = true }

    #expect(!showsHub)
    #expect(hub.activeWorkspace == hub.store.workspaces.last?.id)
    #expect(hub.toast?.workspace == "Hooli")
  }

  @Test func `opening a workspace ends Slashie's claim on the front`() throws {
    DockIcon.lastBroughtForward = .now

    hub.open(try #require(hub.store.workspaces.first))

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
