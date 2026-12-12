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
  /// Why each item didn't open, from the last workspace opened.
  var openFailures: [Item.ID: String] = [:]
  var toast: OpenToast?
  /// The workspace opened last since launch; the menu bar popover marks it.
  var activeWorkspace: Workspace.ID?
  let hotkeys = GlobalHotkeys()
  /// The one hotkey recorder listening, across the hub and Settings. A combo Slashie registered
  /// reaches the app as a hotkey press, not a key event, so a press goes to it instead of opening
  /// a workspace; the combos stay registered, where letting them go would let another app take
  /// them.
  var hotkeyListener: HotkeyListener?

  struct HotkeyListener {
    let id: UUID
    let record: (Hotkey) -> Void
  }

  enum HotkeyRefusal: Equatable {
    case usedBy(workspace: String)
    case taken
  }

  struct OpenToast: Equatable {
    let id = UUID()
    let workspace: String
    let apps: Set<Item.ID>
    let tabs: Set<Item.ID>
    var failed: Set<Item.ID> = []

    var openingApps: Int { apps.subtracting(failed).count }
    var openingTabs: Int { tabs.subtracting(failed).count }

    // The name goes in as plain text: interpolated into a localized string, it is read as Markdown.
    // The isolates keep a right-to-left name from pulling the counts after it into its run. The
    // name's own isolate marks must balance, or they end that run early or carry it past the
    // name: an unmatched closing mark goes, and each initiator left open is closed.
    var message: AttributedString {
      var name = String.UnicodeScalarView()
      var openIsolates = 0
      for scalar in workspace.unicodeScalars {
        switch scalar.value {
        case 0x2066...0x2068: openIsolates += 1
        case 0x2069 where openIsolates == 0: continue
        case 0x2069: openIsolates -= 1
        default: break
        }
        name.append(scalar)
      }
      let workspace =
        "\u{2068}\(String(name))\(String(repeating: "\u{2069}", count: openIsolates + 1))"
      if openingApps + openingTabs == 0 {
        return AttributedString("Couldn’t open \(workspace) · ")
          + AttributedString(localized: "^[\(failed.count) item](inflect: true) failed")
      }
      var message =
        AttributedString("Opening \(workspace) · ")
        + AttributedString(
          localized: "^[\(openingApps) app](inflect: true), ^[\(openingTabs) tab](inflect: true)")
      if !failed.isEmpty {
        message += AttributedString(localized: " · ^[\(failed.count) item](inflect: true) failed")
      }
      return message
    }
  }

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
    hotkeys.onPress = { [unowned self] id in
      guard let workspace = store.workspaces.first(where: { $0.id == id }) else { return }
      if let hotkeyListener, let hotkey = workspace.hotkey { return hotkeyListener.record(hotkey) }
      // The hub's Open Workspace is disabled for these; a hotkey has no button to grey out.
      guard workspace.items.contains(where: \.isEnabled) else { return NSSound.beep() }
      open(workspace)
    }
    hotkeys.sync(store.workspaces)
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

  /// Adds `workspace` with the first free default hotkey, or none when all nine are held.
  func add(_ workspace: Workspace) {
    var workspace = workspace
    workspace.hotkey = Hotkey.firstFreeDefault(among: store.workspaces)
    store.workspaces.append(workspace)
    hotkeys.sync(store.workspaces)
    selection = workspace.id
  }

  /// Gives a workspace `hotkey`, or clears it with nil. Returns why it was refused, leaving the
  /// old binding: another workspace holds the combo, or another app does.
  func setHotkey(_ hotkey: Hotkey?, for id: Workspace.ID) -> HotkeyRefusal? {
    guard let index = store.workspaces.firstIndex(where: { $0.id == id }) else { return nil }
    if let hotkey,
      let holder = store.workspaces.first(where: { $0.id != id && $0.hotkey == hotkey })
    {
      return .usedBy(workspace: holder.name)
    }
    guard hotkeys.rebind(id, to: hotkey) else { return .taken }
    store.workspaces[index].hotkey = hotkey
    return nil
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

  func open(_ workspace: Workspace) {
    commitName()
    let workspace = store.workspaces.first { $0.id == workspace.id } ?? workspace
    let plan = LaunchPlan(
      workspace,
      installed: Set(ChromiumBrowser.allCases.filter(\.isInstalled)),
      browsers: ChromiumBrowser.detectInstalled())
    let toast = OpenToast(
      workspace: workspace.name,
      apps: Set(workspace.apps.map(\.item).filter(\.isEnabled).map(\.id)),
      tabs: Set(workspace.tabs.map(\.item).filter(\.isEnabled).map(\.id)))
    self.toast = toast
    activeWorkspace = workspace.id
    openFailures = [:]
    plan.run { item, message in
      self.openFailures[item] = message
      if self.toast?.id == toast.id { self.toast?.failed.insert(item) }
    }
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
    defer { hotkeys.sync(store.workspaces) }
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
