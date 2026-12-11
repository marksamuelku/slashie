import SwiftUI

/// The hub window's state, shared with the menu bar commands.
@Observable @MainActor
final class Hub {
  let store: WorkspaceStore
  var selection: Workspace.ID?
  var isCreatingWorkspace = false
  var pendingDeletion: Workspace?

  init(store: WorkspaceStore) {
    self.store = store
    selection = store.workspaces.first?.id
  }

  var selectedWorkspace: Workspace? {
    store.workspaces.first { $0.id == selection }
  }

  /// Resolved by id, so an edit never lands on another workspace after the list changes.
  func binding(for workspace: Workspace) -> Binding<Workspace> {
    Binding(
      get: { self.store.workspaces.first { $0.id == workspace.id } ?? workspace },
      set: { updated in
        if let index = self.store.workspaces.firstIndex(where: { $0.id == workspace.id }) {
          self.store.workspaces[index] = updated
        }
      })
  }

  func add(_ workspace: Workspace) {
    store.workspaces.append(workspace)
    selection = workspace.id
  }

  func duplicate(_ workspace: Workspace) {
    add(workspace.duplicated(among: store.workspaces))
  }

  func delete(_ workspace: Workspace) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
    selection = nil
    store.workspaces.remove(at: index)
    selection =
      store.workspaces.indices.contains(index)
      ? store.workspaces[index].id : store.workspaces.last?.id
  }
}
