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

  @Test(arguments: [
    ([], "Opening *Draft* Plan_v2 [beta] · 1 app, 2 tabs"),
    (["tab"], "Opening *Draft* Plan_v2 [beta] · 1 app, 1 tab · 1 item failed"),
    (["app", "tab", "tab2"], "Couldn’t open *Draft* Plan_v2 [beta] · 3 items failed"),
  ])
  func `the open toast shows the workspace name as typed`(failed: [String], expected: String) {
    let ids = ["app": UUID(), "tab": UUID(), "tab2": UUID()]
    let toast = Hub.OpenToast(
      workspace: "*Draft* Plan_v2 [beta]", apps: [ids["app"]!], tabs: [ids["tab"]!, ids["tab2"]!],
      failed: Set(failed.map { ids[$0]! }))

    #expect(String(toast.message.characters) == expected)
  }
}
