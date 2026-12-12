import SwiftUI

/// The hub window's state, shared with the menu bar commands.
@Observable @MainActor
final class Hub {
  let store: WorkspaceStore
  /// Changing it saves the typed name of the workspace being left.
  var selection: Workspace.ID? {
    willSet { commitName() }
    didSet {
      nameDraft = selectedWorkspace?.name ?? ""
      isNameRefused = false
    }
  }
  /// The selected workspace's name as typed in the editor. It lives here, not in the editor, so
  /// every action that reads the workspace (duplicate, selecting another) saves it first.
  var nameDraft: String
  /// The last save of `nameDraft` was refused. Editing the name field clears it.
  var isNameRefused = false
  /// Re-checked against the current list, so the error goes once the clashing workspace does.
  var nameError: Workspace.NameError? {
    guard isNameRefused,
      case .failure(let error) = Workspace.validatedName(
        nameDraft, excluding: selection, among: store.workspaces)
    else { return nil }
    return error
  }
  var isCreatingWorkspace = false
  var isAddingTab = false
  var editingApp: Item?
  var pendingDeletion: Workspace?

  /// A sheet or the delete confirmation is up. The menu bar commands stay enabled behind it, and
  /// one fired there would act on the window behind or pop its sheet up once this one closes.
  var isPresenting: Bool {
    isCreatingWorkspace || isAddingTab || editingApp != nil || pendingDeletion != nil
  }

  /// The menu bar's commands on the selected workspace can run.
  var canEditSelection: Bool { selection != nil && !isPresenting }

  init(store: WorkspaceStore) {
    self.store = store
    selection = store.workspaces.first?.id
    nameDraft = store.workspaces.first?.name ?? ""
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

  /// Saves `nameDraft` to the selected workspace, or sets `isNameRefused` and saves nothing.
  /// Returns false when the name was refused.
  @discardableResult func commitName() -> Bool {
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }),
      store.workspaces[index].name != nameDraft
    else { return true }
    switch Workspace.validatedName(nameDraft, excluding: selection, among: store.workspaces) {
    case .success(let name):
      store.workspaces[index].name = name
      nameDraft = name
      return true
    case .failure:
      isNameRefused = true
      return false
    }
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  func duplicate(_ workspace: Workspace) {
    guard commitName() else { return }
    let current = store.workspaces.first { $0.id == workspace.id } ?? workspace
    add(current.duplicated(among: store.workspaces))
  }

  /// Adds the apps chosen in the Applications panel to the selected workspace.
  func addApps() {
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }) else { return }
    store.workspaces[index].items += AppItem.chooseFromApplications(
      excluding: store.workspaces[index].apps.map(\.app)
    ).map { Item(kind: .app($0)) }
  }

  func revertName() {
    nameDraft = selectedWorkspace?.name ?? ""
    isNameRefused = false
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  /// Returns false when the name was refused.
  @discardableResult func select(_ id: Workspace.ID) -> Bool {
    guard commitName() else { return false }
    selection = id
    return true
  }

  /// Selects the workspace `offset` rows away in the sidebar; past either end the selection stays.
  func moveSelection(by offset: Int) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }),
      store.workspaces.indices.contains(index + offset)
    else { return }
    select(store.workspaces[index + offset].id)
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  func requestDeletion(of workspace: Workspace) {
    guard commitName() else { return }
    pendingDeletion = store.workspaces.first { $0.id == workspace.id }
  }

  func delete(_ workspace: Workspace) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
    guard selection == workspace.id else {
      store.workspaces.remove(at: index)
      return
    }
    selection = nil
    store.workspaces.remove(at: index)
    selection =
      store.workspaces.indices.contains(index)
      ? store.workspaces[index].id : store.workspaces.last?.id
  }
}
