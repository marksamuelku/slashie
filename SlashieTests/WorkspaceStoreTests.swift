import Foundation
import Testing

@testable import Slashie

@MainActor struct WorkspaceStoreTests {
  let file = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString).appending(path: "workspaces.json")

  @Test func `edits save and load in a new store`() throws {
    let store = WorkspaceStore(fileURL: file)
    let slack = AppItem(url: URL(filePath: "/Applications/Slack.app"), name: "Slack")
    let tab = TabItem(title: "Board", url: try #require(URL(string: "https://example.com/board")))
    store.workspaces.append(
      Workspace(
        name: "Acme", icon: "briefcase", iconColor: .purple,
        groups: [
          LaunchGroup(items: [Item(kind: .app(slack))]),
          LaunchGroup(
            name: "Morning", display: TargetDisplay(id: UUID(), name: "Studio Display"),
            items: [Item(kind: .tab(tab))]),
        ],
        browserProfile: .chromium(.brave, profileDirectory: "Profile 2"),
        hotkey: Hotkey(keyCode: 40, modifiers: 256, key: "K")))
    store.workspaces.append(Workspace(name: "Globex", icon: "house", browserProfile: .safari))
    store.workspaces[0].groups[0].items[0].isEnabled = false
    store.workspaces[0].groups[0].items[0].kind = .app(
      AppItem(
        url: slack.url, name: "Slack", opens: [URL(filePath: "/tmp/Ledger.xlsx")], note: "#ops"))

    #expect(WorkspaceStore(fileURL: file).workspaces == store.workspaces)
    #expect(store.problem == nil)
  }

  @Test(arguments: [
    "",
    #", "browserProfile": {"browser": "org.mozilla.firefox", "profileDirectory": "x"}"#,
  ])
  func `a workspace with no profile, or one it doesn't know, loads with none`(
    profile: String
  ) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(
      #"[{"id": "\#(UUID())", "name": "Acme", "icon": "briefcase", "items": []\#(profile)}]"#.utf8
    ).write(to: file)

    let store = WorkspaceStore(fileURL: file)

    #expect(store.problem == nil)
    #expect(store.workspaces.map(\.name) == ["Acme"])
    #expect(store.workspaces.first?.browserProfile == nil)
  }

  @Test(arguments: ["", #", "iconColor": "teal""#, #", "iconColor": 3"#])
  func `a missing or unknown icon colour loads as Default and costs nothing else`(
    iconColor: String
  ) throws {
    let (id, group) = (UUID(), UUID())
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(
      """
      [{"id": "\(id)", "name": "Acme", "icon": "briefcase"\(iconColor),
        "groups": [{"id": "\(group)", "name": "Main", "items": []}],
        "hotkey": {"keyCode": 40, "modifiers": 256, "key": "K"}, "switchBehavior": "quit"}]
      """.utf8
    ).write(to: file)

    let store = WorkspaceStore(fileURL: file)

    #expect(store.problem == nil)
    #expect(
      store.workspaces == [
        Workspace(
          id: id, name: "Acme", icon: "briefcase", groups: [LaunchGroup(id: group)],
          hotkey: Hotkey(keyCode: 40, modifiers: 256, key: "K"), switchBehavior: .quit)
      ])
  }

  @Test func `Default is saved by leaving the icon colour out`() throws {
    let store = WorkspaceStore(fileURL: file)
    store.workspaces = [Workspace(name: "Acme", icon: "briefcase")]
    #expect(try !String(contentsOf: file, encoding: .utf8).contains("iconColor"))
  }

  @Test
  func `workspaces saved before hotkeys get the free defaults in order, and a cleared one none`()
    throws
  {
    let one = #"{"keyCode": 18, "modifiers": 6400, "key": "1"}"#
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(
      """
      [{"id": "\(UUID())", "name": "Acme", "icon": "briefcase", "items": []},
       {"id": "\(UUID())", "name": "Globex", "icon": "house", "items": [], "hotkey": \(one)},
       {"id": "\(UUID())", "name": "Initech", "icon": "house", "items": [], "hotkey": null},
       {"id": "\(UUID())", "name": "Hooli", "icon": "house", "items": []}]
      """.utf8
    ).write(to: file)

    #expect(
      WorkspaceStore(fileURL: file).workspaces.map(\.hotkey)
        == [Hotkey.defaults[1], Hotkey.defaults[0], nil, Hotkey.defaults[2]])
  }

  @Test func `a missing file starts empty`() {
    let store = WorkspaceStore(fileURL: file)

    #expect(store.workspaces.isEmpty)
    #expect(store.problem == nil)
  }

  @Test func `an unreadable file is kept aside and never overwritten`() throws {
    let garbage = Data("not json".utf8)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try garbage.write(to: file)

    let store = WorkspaceStore(fileURL: file)
    #expect(store.workspaces.isEmpty)
    guard case .unreadable(let aside?) = store.problem else {
      Issue.record("expected .unreadable, got \(String(describing: store.problem))")
      return
    }
    #expect(aside.lastPathComponent.hasPrefix("workspaces-unreadable-"))
    #expect(try Data(contentsOf: aside) == garbage)

    store.workspaces.append(Workspace(name: "Acme", icon: "briefcase"))
    #expect(try Data(contentsOf: aside) == garbage)
    #expect(WorkspaceStore(fileURL: file).workspaces == store.workspaces)
  }

  @Test func `a second unreadable file in the same second is kept beside the first`() throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("first".utf8).write(to: file)
    let first = try #require(WorkspaceStore.keepAside(file))
    try Data("second".utf8).write(to: file)
    let second = try #require(WorkspaceStore.keepAside(file))

    #expect(try String(contentsOf: first, encoding: .utf8) == "first")
    #expect(try String(contentsOf: second, encoding: .utf8) == "second")
  }

  @Test func `a test run keeps off the real file`() {
    #expect(!WorkspaceStore.defaultFileURL.path.hasPrefix(URL.applicationSupportDirectory.path))
  }
}
