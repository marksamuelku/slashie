import SwiftUI

/// The hub window's state, shared with the menu bar commands.
@Observable @MainActor
final class Hub {
  let store: WorkspaceStore
  let settings: AppSettings
  /// Changing it saves the typed names of the workspace being left.
  var selection: Workspace.ID? {
    willSet { commitName() }
    didSet {
      nameDraft = selectedWorkspace?.name ?? ""
      refusedName = nil
      if selection == nil { isEditing = false }
    }
  }
  /// The window shows the selected workspace's editor in place of the grid. Not saved: the window
  /// opens on the grid at each launch.
  private(set) var isEditing = false
  /// How far down the grid is scrolled, kept while the editor replaces it. Not observed: it changes
  /// on every scroll step, and a view that read it would redraw each time.
  @ObservationIgnored var gridOffset: CGFloat = 0
  /// The selected workspace's name as typed in the editor. It lives here, not in the editor, so
  /// every action that reads the workspace (duplicate, selecting another) saves it first.
  var nameDraft: String
  /// The draft the last save refused, on one line. Its error shows while the draft still reads as
  /// that name.
  var refusedName: String?
  /// Re-checked against the current list, so the error goes once the clashing workspace does.
  var nameError: Workspace.NameError? {
    guard refusedName == nameDraft.oneLine,
      case .failure(let error) = Workspace.validatedName(
        nameDraft, excluding: selection, among: store.workspaces)
    else { return nil }
    return error
  }
  var isCreatingWorkspace = false
  /// The capture sheet is up; nil while it is closed.
  var capture: CaptureRequest?
  /// The group the tab sheet adds to; nil while the sheet is closed.
  var addingTabTo: LaunchGroup.ID? {
    didSet { if addingTabTo != nil { showEditor() } }
  }
  var editingApp: Item?
  var pendingDeletion: Workspace?
  /// The group "Delete Group…" asks about.
  var pendingGroupDeletion: LaunchGroup? {
    didSet { if pendingGroupDeletion != nil { showEditor() } }
  }
  /// The group name being typed in the editor. It lives here, like `nameDraft`, so selecting
  /// another workspace or quitting saves it; until then, menus and dialogs show the saved name.
  var groupNameDraft: (group: LaunchGroup.ID, name: String)?
  /// The group whose name field the editor focuses next: a new group's, or one picked to rename
  /// from a menu.
  var groupNameToFocus: LaunchGroup.ID? {
    didSet { if groupNameToFocus != nil { showEditor() } }
  }
  /// What the editor expands and scrolls to next.
  var reveal: Reveal? {
    didSet { if reveal != nil { showEditor() } }
  }
  /// `reveal` for the editor of `id` to act on. An editor another one is replacing is still on
  /// screen, and would clear it before the new one read it.
  func reveal(in id: Workspace.ID) -> Reveal? { selection == id ? reveal : nil }
  /// The workspace whose window layout waits on the Forget confirmation.
  var pendingLayoutForget: Workspace?
  /// The last Save Window Layout, which the Window Layout card reports for about 3 s.
  var layoutSave: LayoutSave?
  /// The workspaces whose Save Window Layout is still reading frames.
  var savingLayouts: Set<Workspace.ID> = []
  /// Read again whenever Slashie becomes active, so the editor's note goes once the person
  /// grants it.
  var isAccessibilityGranted = Permission.accessibility.isGranted
  /// Why each item didn't open, from the last open that included it. `failures(in:)` gives the ones
  /// that still stand.
  private var openFailures: [Item.ID: OpenFailure] = [:]
  /// The last open that included each item: only its failures mark the item, as a group launch or
  /// another open of the workspace can come before an earlier open's late failure.
  @ObservationIgnored private var attempts: [Item.ID: OpenAttempt] = [:]
  var toast: OpenToast?
  /// Made the first time a toast floats.
  @ObservationIgnored private var floatingToast: FloatingToast?
  /// Made the first time the quick switcher shows.
  @ObservationIgnored private var quickSwitcher: QuickSwitcherPanel?
  private let effects: OpenEffects
  /// Whether the toast goes to the floating panel, given the panel already made, if any.
  private let toastFloats: @MainActor (FloatingToast?) -> Bool
  /// The workspace opened last since launch; the menu bar popover marks it.
  var activeWorkspace: Workspace.ID?
  /// What onboarding's Try It ticks; it clears this as Try It shows.
  var reached: Set<Onboarding.Reached> = []
  /// The Settings tab on screen. It lives here so "Show in Settings" can open Settings on Browsers.
  var settingsTab = SettingsTab.general
  let hotkeys = GlobalHotkeys()
  /// The one hotkey recorder listening, across the hub and Settings. A combo Slashie registered
  /// reaches the app as a hotkey press, not a key event, so a press goes to it instead of opening
  /// a workspace; the combos stay registered, where letting them go would let another app take
  /// them.
  var hotkeyListener: HotkeyListener?

  /// What opening a workspace does outside Slashie: a test replaces it, so that none launches,
  /// hides or quits a real app.
  struct OpenEffects {
    var detectBrowsers:
      @MainActor () -> (installed: Set<ChromiumBrowser>, detected: [DetectedBrowser]) = {
        (Set(ChromiumBrowser.allCases.filter(\.isInstalled)), ChromiumBrowser.detectInstalled())
      }
    /// The closure gets each item macOS reports it couldn't open, some long after the launch.
    var launch: @MainActor (LaunchPlan, @escaping @MainActor (Item.ID, String) -> Void) -> Void = {
      $0.run(failed: $1)
    }
    var leaveOthers:
      @MainActor (SwitchBehavior, Workspace.ID, [Workspace], [DetectedBrowser]) -> Void = {
        $0.leaveOthers(keeping: $1, among: $2, browsers: $3)
      }
  }

  /// An item as an open tried it.
  private struct OpenAttempt {
    let open: UUID
    let kind: Item.Kind
    let profile: BrowserTarget?
  }

  private struct OpenFailure {
    let message: String
    /// Where the editor explains it.
    let reveal: Reveal
    /// What was tried: the failure stands only while the item is still that.
    let kind: Item.Kind
    let profile: BrowserTarget?

    func stands(for item: Item, in profile: BrowserTarget?) -> Bool {
      guard item.isEnabled else { return false }
      return switch (kind, item.kind) {
      case (.app(let tried), .app(let app)): tried.url == app.url && tried.opens == app.opens
      case (.tab(let tried), .tab(let tab)): tried.url == tab.url && self.profile == profile
      default: false
      }
    }
  }

  enum Reveal: Equatable {
    case item(Item.ID)
    case setting(WorkspaceSetting)
  }

  struct HotkeyListener {
    let id: UUID
    let record: (Hotkey) -> Void
  }

  enum HotkeyRefusal: Equatable {
    case usedBy(workspace: String)
    case usedByQuickSwitcher
    case taken
  }

  struct CaptureRequest: Identifiable {
    let id = UUID()
    /// The workspace Save To is on; nil for New Workspace. The sheet keeps it current as the
    /// person picks, so onboarding's capture card can tell where the open sheet saves.
    var saveTo: Workspace.ID?
  }

  struct LayoutSave: Equatable {
    let id = UUID()
    let workspace: Workspace.ID
    let saved: Int
    let skipped: [SkippedApp]
    let notRunning: Int
  }

  struct SkippedApp: Equatable {
    let name: String
    let reason: WindowLayout.Skip
  }

  struct OpenToast: Equatable {
    let id = UUID()
    let workspace: String
    let apps: Set<Item.ID>
    let tabs: Set<Item.ID>
    var failed: Set<Item.ID> = []
    /// A link named no saved workspace: `workspace` is the name it gave, and the toast says so in
    /// place of the counts.
    var isUnknownName = false
    /// Shown at the bottom-right of the screen instead of in the hub, whose toast corner wasn't in
    /// view when the toast last changed.
    var floats = false

    var openingApps: Int { apps.subtracting(failed).count }
    var openingTabs: Int { tabs.subtracting(failed).count }

    /// The whole line, as VoiceOver reads it. The toast lays out its three parts apart, so that
    /// only the name truncates.
    var message: AttributedString { AttributedString(lead + name) + counts }

    var lead: String {
      if isUnknownName { return "No workspace named “" }
      return openingApps + openingTabs == 0 ? "Couldn’t open " : "Opening "
    }

    // The name goes in as plain text: interpolated into a localized string, it is read as Markdown.
    // The isolates keep a right-to-left name from pulling the counts after it into its run. The
    // name's own isolate marks must balance, or they end that run early or carry it past the
    // name: an unmatched closing mark goes, and each initiator left open is closed.
    var name: String {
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
      return "\u{2068}\(String(name))\(String(repeating: "\u{2069}", count: openIsolates + 1))"
    }

    var counts: AttributedString {
      if isUnknownName { return AttributedString("”") }
      if openingApps + openingTabs == 0 {
        return AttributedString(" · ")
          + AttributedString(localized: "^[\(failed.count) item](inflect: true) failed")
      }
      var counts =
        AttributedString(" · ")
        + AttributedString(
          localized: "^[\(openingApps) app](inflect: true), ^[\(openingTabs) tab](inflect: true)")
      if !failed.isEmpty {
        counts += AttributedString(localized: " · ^[\(failed.count) item](inflect: true) failed")
      }
      return counts
    }
  }

  /// A sheet or the delete confirmation is up. The menu bar commands stay enabled behind it, and
  /// one fired there would act on the window behind or pop its sheet up once this one closes.
  var isPresenting: Bool {
    isCreatingWorkspace || capture != nil || addingTabTo != nil || editingApp != nil
      || pendingDeletion != nil
      || pendingGroupDeletion != nil || pendingLayoutForget != nil
  }

  /// The menu bar's commands on the selected workspace can run.
  var canEditSelection: Bool { selection != nil && !isPresenting }

  /// Workspace › Edit Workspace: on the grid, with a tile selected.
  var canEditWorkspace: Bool { canEditSelection && !isEditing }

  /// Workspace › Show All Workspaces: in the editor.
  var canShowAllWorkspaces: Bool { isEditing && !isPresenting }

  init(
    store: WorkspaceStore, settings: AppSettings, effects: OpenEffects = OpenEffects(),
    toastFloats: @escaping @MainActor (FloatingToast?) -> Bool = FloatingToast.floats(panel:)
  ) {
    self.store = store
    self.settings = settings
    self.effects = effects
    self.toastFloats = toastFloats
    selection = store.workspaces.first?.id
    nameDraft = store.workspaces.first?.name ?? ""
    hotkeys.onPress = { [unowned self] owner in
      switch owner {
      case .quickSwitcher:
        if let hotkeyListener, let hotkey = settings.quickSwitcherHotkey {
          return hotkeyListener.record(hotkey)
        }
        toggleQuickSwitcher()
      case .workspace(let id):
        guard let workspace = store.workspaces.first(where: { $0.id == id }) else { return }
        if let hotkeyListener, let hotkey = workspace.hotkey {
          return hotkeyListener.record(hotkey)
        }
        // The hub's Open Workspace is disabled for these; a hotkey has no button to grey out.
        guard workspace.items.contains(where: \.isEnabled) else { return NSSound.beep() }
        reached.insert(.hotkey(id))
        open(workspace)
      }
    }
    syncHotkeys()
    NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.isAccessibilityGranted = Permission.accessibility.isGranted
      }
    }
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
    workspace.hotkey = Hotkey.firstFreeDefault(
      among: store.workspaces, quickSwitcher: settings.quickSwitcherHotkey)
    store.workspaces.append(workspace)
    syncHotkeys()
    selection = workspace.id
  }

  /// New Workspace's Create: adds `workspace` and opens its editor, where its tabs are added. A
  /// capture saves without opening anything.
  func create(_ workspace: Workspace) {
    add(workspace)
    edit(workspace.id)
  }

  private func syncHotkeys() {
    hotkeys.sync(store.workspaces, quickSwitcher: settings.quickSwitcherHotkey)
  }

  /// Gives a workspace or the quick switcher `hotkey`, or clears it with nil. Returns why it was
  /// refused, leaving the old binding: a workspace or the switcher holds the combo, or another
  /// app does.
  func setHotkey(_ hotkey: Hotkey?, for owner: GlobalHotkeys.Owner) -> HotkeyRefusal? {
    if let hotkey {
      if let holder = store.workspaces.first(where: {
        .workspace($0.id) != owner && $0.hotkey == hotkey
      }) {
        return .usedBy(workspace: holder.name)
      }
      if owner != .quickSwitcher && settings.quickSwitcherHotkey == hotkey {
        return .usedByQuickSwitcher
      }
    }
    switch owner {
    case .workspace(let id):
      guard let index = store.workspaces.firstIndex(where: { $0.id == id }) else { return nil }
      guard hotkeys.rebind(owner, to: hotkey) else { return .taken }
      store.workspaces[index].hotkey = hotkey
    case .quickSwitcher:
      guard hotkeys.rebind(owner, to: hotkey) else { return .taken }
      settings.quickSwitcherHotkey = hotkey
    }
    return nil
  }

  /// Shows the quick switcher, or closes it when it shows.
  func toggleQuickSwitcher() {
    let panel = quickSwitcher ?? QuickSwitcherPanel(hub: self)
    quickSwitcher = panel
    if panel.isVisible {
      panel.close()
    } else {
      panel.show()
      reached.insert(.quickSwitcher)
    }
  }

  /// Saves `nameDraft` to the selected workspace, or sets `refusedName` and saves nothing. Either
  /// way the last refusal goes, so a later draft shows no error before its own commit. A group
  /// name being typed is saved too: every action that reads the workspace commits first.
  /// Returns false when the name was refused.
  @discardableResult func commitName() -> Bool {
    commitGroupName()
    refusedName = nil
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }),
      store.workspaces[index].name != nameDraft
    else { return true }
    switch Workspace.validatedName(nameDraft, excluding: selection, among: store.workspaces) {
    case .success(let name):
      store.workspaces[index].name = name
      nameDraft = name
      return true
    case .failure:
      // The field shows only a draft's first line, so the error would seem to refuse that line.
      nameDraft = nameDraft.oneLine
      refusedName = nameDraft
      return false
    }
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  func duplicate(_ workspace: Workspace) {
    guard commitName() else { return }
    let current = store.workspaces.first { $0.id == workspace.id } ?? workspace
    add(current.duplicated(among: store.workspaces))
  }

  private func updateSelection(_ change: (inout Workspace) -> Void) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }) else { return }
    change(&store.workspaces[index])
  }

  /// The workspace `group` is in, whichever is selected: a sheet or dialog acts on the workspace it
  /// was opened for.
  private func index(holding group: LaunchGroup.ID) -> Int? {
    store.workspaces.firstIndex { $0.groups.contains { $0.id == group } }
  }

  func add(_ items: [Item], to group: LaunchGroup.ID) {
    guard let index = index(holding: group) else { return }
    store.workspaces[index].add(items, to: group)
  }

  /// Saves what the app sheet edits, and only that: a frame saved while it was open stays.
  func saveApp(_ edited: AppItem, to id: Item.ID) {
    guard
      let index = store.workspaces.firstIndex(where: { $0.items.contains { $0.id == id } })
    else { return }
    store.workspaces[index].updateItem(id) {
      guard case .app(var app) = $0.kind else { return }
      app.opens = edited.opens
      app.note = edited.note
      $0.kind = .app(app)
    }
  }

  /// Adds the apps chosen in the Applications panel to `group`.
  func addApps(to group: LaunchGroup.ID) {
    guard let index = index(holding: group) else { return }
    let workspace = store.workspaces[index]
    // The panel runs before the store is touched: while it is up the hub redraws and reads the
    // store, which crashes on an exclusive access still open.
    let apps = AppItem.chooseFromApplications(excluding: workspace.apps.map(\.app))
    add(apps.map { Item(kind: .app($0)) }, to: group)
  }

  func commitGroupName() {
    guard let draft = groupNameDraft else { return }
    groupNameDraft = nil
    updateSelection { $0.renameGroup(draft.group, to: draft.name) }
  }

  /// Adds a group at the end of the selected workspace and asks the editor to focus its name.
  func addGroup() {
    updateSelection { groupNameToFocus = $0.addGroup() }
  }

  func moveGroup(_ id: LaunchGroup.ID, by offset: Int) {
    updateSelection { $0.moveGroup(id, by: offset) }
  }

  /// Asks before deleting a group with items; an empty one goes at once.
  func requestGroupDeletion(_ group: LaunchGroup) {
    if group.items.isEmpty {
      deleteGroup(group.id)
    } else {
      pendingGroupDeletion = group
    }
  }

  func deleteGroup(_ id: LaunchGroup.ID) {
    guard let index = index(holding: id) else { return }
    store.workspaces[index].deleteGroup(id)
  }

  /// The group that takes the items of the deleted group `id`.
  func heir(of id: LaunchGroup.ID) -> LaunchGroup? {
    index(holding: id).flatMap { store.workspaces[$0].heir(of: id) }
  }

  func revertName() {
    nameDraft = selectedWorkspace?.name ?? ""
    refusedName = nil
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  /// Returns false when the name was refused.
  @discardableResult func select(_ id: Workspace.ID) -> Bool {
    guard commitName() else { return false }
    selection = id
    return true
  }

  /// Shows the editor for `id`, selecting it. Does nothing while the name field holds a refused
  /// name, unless `id` is the workspace already selected. Returns false when it did nothing.
  @discardableResult func edit(_ id: Workspace.ID) -> Bool {
    guard selection == id || select(id) else { return false }
    isEditing = true
    return true
  }

  /// The tab sheet, the group delete dialog and the group name fields are the editor's: asked for
  /// from the Workspace menu on the grid, they bring the editor up, where their result shows.
  private func showEditor() {
    if selection != nil { isEditing = true }
  }

  /// The hub window closed: it reopens on the grid. A refused typed name is dropped, as there is
  /// no editor left to correct it in.
  func windowClosed() {
    if !commitName() { revertName() }
    isEditing = false
  }

  /// Back to the grid, with the edited workspace still selected. Does nothing while the name field
  /// holds a refused name, so the typed text and its error stay.
  func showAllWorkspaces() {
    guard commitName() else { return }
    isEditing = false
  }

  /// Opens every group of `workspace`, or only `group` ("Launch Group"), which never hides or
  /// quits anything.
  func open(_ workspace: Workspace, group: LaunchGroup.ID? = nil) {
    commitName()
    openSaved(store.workspaces.first { $0.id == workspace.id } ?? workspace, group: group)
  }

  /// An open that can launch nothing only reports why: the active workspace stays active, and no
  /// other app or window is touched.
  private func openSaved(_ workspace: Workspace, group: LaunchGroup.ID? = nil) {
    let groups = workspace.groups.filter { group == nil || $0.id == group }
    let (installed, browsers) = effects.detectBrowsers()
    let plan = LaunchPlan(
      groups, browserProfile: workspace.browserProfile, installed: installed, browsers: browsers)
    let toast = OpenToast(
      workspace: group == nil ? workspace.name : "\(workspace.name) › \(groups[0].name)",
      apps: Set(groups.flatMap(\.apps).map(\.item).filter(\.isEnabled).map(\.id)),
      tabs: Set(groups.flatMap(\.tabs).map(\.item).filter(\.isEnabled).map(\.id)))
    show(toast)
    for item in groups.flatMap(\.items) {
      openFailures[item.id] = nil
      attempts[item.id] = OpenAttempt(
        open: toast.id, kind: item.kind, profile: workspace.browserProfile)
    }
    for (item, message) in plan.failures {
      // A tab the plan leaves out has nothing wrong of its own: the workspace has no profile that
      // can open it.
      recordOpenFailure(
        item, message, from: toast.id,
        reveal: toast.tabs.contains(item) ? .setting(.browserProfile) : .item(item))
    }
    guard !plan.opensNothing else { return }
    activeWorkspace = workspace.id
    DockIcon.lastBroughtForward = .distantPast
    effects.launch(plan) { self.recordOpenFailure($0, $1, from: toast.id, reveal: .item($0)) }
    guard group == nil else { return }
    effects.leaveOthers(
      workspace.switchBehavior ?? settings.switchBehavior, workspace.id, store.workspaces, browsers)
  }

  /// A `slashie://open/<name>` link: opens the workspace it names, as a hotkey does. With no
  /// workspace of that name, `showHub` brings the hub forward and the toast says so. Any other link
  /// does nothing.
  func openLink(_ url: URL, showHub: () -> Void) {
    guard let name = WorkspaceLink.name(in: url) else { return }
    guard let workspace = WorkspaceLink.workspace(named: name, among: store.workspaces) else {
      showHub()
      show(OpenToast(workspace: name, apps: [], tabs: [], isUnknownName: true))
      return
    }
    openFromLauncher(workspace.id)
  }

  /// A link or the Open Workspace intent. Neither has an Open button to grey out, so a workspace
  /// with nothing to open, or one deleted since the shortcut was made, beeps, as a hotkey does.
  /// Unlike a hotkey it saves no name being typed in the editor: a web page can send a link, and
  /// no link changes saved data.
  func openFromLauncher(_ id: Workspace.ID) {
    guard let workspace = store.workspaces.first(where: { $0.id == id }),
      workspace.items.contains(where: \.isEnabled)
    else { return NSSound.beep() }
    openSaved(workspace)
  }

  /// Focus Mode: hides the other workspaces' apps and minimizes their profile windows as Hide
  /// Others does, keeping the active workspace's. An active id no longer listed keeps nothing and
  /// hides every workspace's, so it runs only while the active workspace is listed.
  func hideOthersOfActiveWorkspace() {
    guard let activeWorkspace else { return }
    effects.leaveOthers(
      .hide, activeWorkspace, store.workspaces, effects.detectBrowsers().detected)
  }

  /// Marks `item` with why it didn't open, unless a newer open cleared its mark since. Tab
  /// failures arrive up to 10 s per group after the open, long after its toast is gone.
  private func recordOpenFailure(
    _ item: Item.ID, _ message: String, from open: UUID, reveal: Reveal
  ) {
    guard let attempt = attempts[item], attempt.open == open else { return }
    openFailures[item] = OpenFailure(
      message: message, reveal: reveal, kind: attempt.kind, profile: attempt.profile)
    guard var current = toast, current.id == open else { return }
    current.failed.insert(item)
    place(current)
  }

  /// The items of `workspace` its last opens left out, each with why. One changed, turned off or
  /// given another browser profile since is no longer among them.
  func failures(in workspace: Workspace) -> [Item.ID: String] {
    workspace.items.reduce(into: [:]) { failures, item in
      if let failure = openFailures[item.id],
        failure.stands(for: item, in: workspace.browserProfile)
      {
        failures[item.id] = failure.message
      }
    }
  }

  /// Shows the editor for `id` at the first thing its last opens left out, in the order the editor
  /// lists them, or at the setting that fixes it. Opens nothing.
  func review(_ id: Workspace.ID) {
    guard edit(id), let workspace = selectedWorkspace else { return }
    let failures = failures(in: workspace)
    let items = workspace.groups.flatMap { $0.apps.map(\.item.id) + $0.tabs.map(\.item.id) }
    reveal = items.first { failures[$0] != nil }.flatMap { openFailures[$0]?.reveal }
  }

  /// Shows `toast` for about 3 s.
  private func show(_ toast: OpenToast) {
    place(toast)
    // Here, not in a view: with the hub window closed no view is left to dismiss it.
    Task {
      try? await Task.sleep(for: .seconds(3))
      guard self.toast?.id == toast.id else { return }
      self.toast = nil
      // After the toast's exit transition, unless another toast showed meanwhile.
      try? await Task.sleep(for: .seconds(0.2))
      if self.toast == nil { floatingToast?.hide() }
    }
  }

  /// Shows `toast` in the hub, or in the floating panel when the hub's toast corner isn't in view.
  /// Checked on every change, not once: the apps an open brings forward can cover the hub after
  /// the toast first shows.
  private func place(_ toast: OpenToast) {
    let wasFloating = self.toast?.id == toast.id && self.toast?.floats == true
    var toast = toast
    toast.floats = toastFloats(floatingToast)
    guard toast.floats else {
      self.toast = toast
      // After the toast's fade out of the panel, unless it floats again meanwhile.
      Task {
        try? await Task.sleep(for: .seconds(0.2))
        if self.toast?.floats != true { self.floatingToast?.hide() }
      }
      return
    }
    // Made before the toast is set: a panel that first renders with the toast already in it shows
    // the toast with no transition.
    let floatingToast = floatingToast ?? FloatingToast(hub: self)
    self.floatingToast = floatingToast
    self.toast = toast
    // Not again while it floats: the panel goes to the main screen, which changes as the opened
    // apps come forward.
    if !wasFloating { floatingToast.show() }
  }

  /// Saves the front-window frame of each of the workspace's apps that is running and has a
  /// window, unless that window is in full screen or minimized. The others keep the frame they
  /// had, if any.
  func saveWindowLayout(of workspace: Workspace) {
    // The Workspace menu item stays enabled for up to a second after a save starts, so the
    // disabled controls alone don't stop a second save.
    guard let apps = store.workspaces.first(where: { $0.id == workspace.id })?.apps,
      savingLayouts.insert(workspace.id).inserted
    else { return }
    let displays = Display.connected()
    let running = NSWorkspace.shared.runningApplications
    Task {
      var frames: [Item.ID: WindowFrame] = [:]
      var skipped: [SkippedApp] = []
      var notRunning = 0
      for (item, app) in apps {
        // By resolved path: a saved bundle URL ends in a slash, and /Applications/Safari.app is a
        // link to the copy that runs.
        guard
          let pid = running.first(where: {
            $0.bundleURL?.resolvingSymlinksInPath().path
              == app.url.resolvingSymlinksInPath().path
          })?.processIdentifier
        else {
          notRunning += 1
          continue
        }
        switch await WindowLayout.capturedWindow(pid: pid, displays: displays) {
        case .shown(_, let frame): frames[item.id] = frame
        case .fullScreen: skipped.append(SkippedApp(name: app.name, reason: .fullScreen))
        case .minimized: skipped.append(SkippedApp(name: app.name, reason: .minimized))
        case .none, .unread: break
        }
      }
      savingLayouts.remove(workspace.id)
      // Applied to the workspace as it is now: the person may have edited it while the frames
      // were read.
      guard let index = store.workspaces.firstIndex(where: { $0.id == workspace.id }) else {
        return
      }
      var updated = store.workspaces[index]
      for (item, var app) in updated.apps {
        guard let frame = frames[item.id] else { continue }
        app.frame = frame
        updated.updateItem(item.id) { $0.kind = .app(app) }
      }
      store.workspaces[index] = updated
      let layoutSave = LayoutSave(
        workspace: workspace.id, saved: frames.count, skipped: skipped, notRunning: notRunning)
      self.layoutSave = layoutSave
      try? await Task.sleep(for: .seconds(3))
      if self.layoutSave?.id == layoutSave.id { self.layoutSave = nil }
    }
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  func requestLayoutForget(of workspace: Workspace) {
    guard commitName() else { return }
    pendingLayoutForget = store.workspaces.first { $0.id == workspace.id }
  }

  func forgetWindowLayout(of workspace: Workspace) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
    var updated = store.workspaces[index]
    for (item, var app) in updated.apps {
      app.frame = nil
      updated.updateItem(item.id) { $0.kind = .app(app) }
    }
    store.workspaces[index] = updated
  }

  /// Selects the workspace `offset` tiles away in the grid, or the first with none selected; past
  /// either end the selection stays.
  func moveSelection(by offset: Int) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == selection }) else {
      if let first = store.workspaces.first { select(first.id) }
      return
    }
    guard store.workspaces.indices.contains(index + offset) else { return }
    select(store.workspaces[index + offset].id)
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay,
  /// or while a sheet or confirmation is up: the quick switcher, which its hotkey shows over one,
  /// would queue the sheet to pop up once that one closes.
  func requestNewWorkspace() {
    guard !isPresenting, commitName() else { return }
    isCreatingWorkspace = true
  }

  /// Opens the capture sheet with Save To on `saveTo`. Does nothing while the name field holds a
  /// refused name, or while a sheet or confirmation is up, as New Workspace does.
  func requestCapture(saveTo: Workspace.ID?) {
    guard !isPresenting, commitName() else { return }
    capture = CaptureRequest(saveTo: saveTo)
  }

  /// Merges a capture into the workspace `id` and selects it.
  func addCapture(
    _ apps: [CapturedApp], tabs: [CapturedTab], profile: BrowserTarget?, to id: Workspace.ID,
    group: LaunchGroup.ID, savesFrames: Bool
  ) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == id }) else { return }
    store.workspaces[index].addCapture(
      apps, tabs: tabs, profile: profile, to: group, savesFrames: savesFrames)
    selection = id
  }

  /// Does nothing while the name field holds a refused name, so the typed text and its error stay.
  func requestDeletion(of workspace: Workspace) {
    guard commitName() else { return }
    pendingDeletion = store.workspaces.first { $0.id == workspace.id }
  }

  func delete(_ workspace: Workspace) {
    guard let index = store.workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
    defer { syncHotkeys() }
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
