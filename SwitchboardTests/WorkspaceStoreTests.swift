import Foundation
import Testing

@testable import Switchboard

@MainActor struct WorkspaceStoreTests {
  let file = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString).appending(path: "workspaces.json")

  @Test func `edits save and load in a new store`() throws {
    let store = WorkspaceStore(fileURL: file)
    let slack = AppItem(url: URL(filePath: "/Applications/Slack.app"), name: "Slack")
    let tab = TabItem(title: "Board", url: try #require(URL(string: "https://example.com/board")))
    store.workspaces.append(
      Workspace(
        name: "Acme", icon: "briefcase", items: [Item(kind: .app(slack)), Item(kind: .tab(tab))],
        browserProfile: .chromium(.brave, profileDirectory: "Profile 2")))
    store.workspaces.append(Workspace(name: "Globex", icon: "house", browserProfile: .safari))
    store.workspaces[0].items[0].isEnabled = false
    store.workspaces[0].items[0].kind = .app(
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
    #expect(try Data(contentsOf: aside) == garbage)

    store.workspaces.append(Workspace(name: "Acme", icon: "briefcase"))
    #expect(try Data(contentsOf: aside) == garbage)
    #expect(WorkspaceStore(fileURL: file).workspaces == store.workspaces)
  }

  @Test func `a test run keeps off the real file`() {
    #expect(!WorkspaceStore.defaultFileURL.path.hasPrefix(URL.applicationSupportDirectory.path))
  }
}
