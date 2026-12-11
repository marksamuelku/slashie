import Foundation
import Testing

@testable import Switchboard

@MainActor struct HubTests {
  let hub = Hub(
    store: WorkspaceStore(
      fileURL: FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString).appending(path: "workspaces.json")))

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

  @Test func `moving the selection saves a typed name first`() {
    hub.nameDraft = "Hooli"

    hub.moveSelection(by: -1)

    #expect(hub.store.workspaces.map(\.name) == ["Acme", "Globex", "Hooli"])
    #expect(hub.selectedWorkspace?.name == "Globex")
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

  @Test func `a refused name is not saved`() throws {
    hub.nameDraft = "acme"

    hub.commitName()

    #expect(hub.nameError == .duplicate)
    #expect(hub.selectedWorkspace?.name == "Initech")
  }

  @Test func `asking to delete saves a typed name first`() throws {
    let initech = try #require(hub.selectedWorkspace)
    hub.nameDraft = "Hooli"

    hub.requestDeletion(of: initech)

    #expect(hub.pendingDeletion?.name == "Hooli")
  }
}
