import SwiftUI

/// The hub's editor for one workspace, which replaces the grid in the window.
struct WorkspaceEditor: View {
  @Binding var workspace: Workspace
  @Bindable var hub: Hub

  @FocusState private var isNameFocused: Bool
  @FocusState private var focusedGroup: LaunchGroup.ID?
  @State private var displays = Display.connected()

  /// With one group the editor shows no group UI.
  private var isGrouped: Bool { workspace.groups.count > 1 }

  var body: some View {
    // The header sits outside the List: inside it, Return hands focus to the list, and a
    // refused name could not be retyped without clicking the field again.
    VStack(spacing: 0) {
      header
        .padding([.horizontal, .top], 24)
        .padding(.bottom, 8)
      if isGrouped {
        Button("New Group", systemImage: "folder.badge.plus", action: hub.addGroup)
          .buttonStyle(SecondaryButtonStyle())
          .frame(maxWidth: .infinity, alignment: .trailing)
          .padding(.horizontal, 24)
      }
      ScrollViewReader { proxy in
        List {
          // In the list, so they scroll with the groups: above it, they leave the groups no room
          // in a short window.
          settingCards
            .listRowSeparator(.hidden)
            .padding(.bottom, 8)
          ForEach(workspace.groups) { group in
            groupSections(group)
          }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .padding(.horizontal, 16)
        // A new group lands at the end, maybe out of view. Scrolling and focusing in the same
        // update as the press that added it does neither (seen with the New Group button): the
        // List hasn't laid out the group's rows yet.
        .onChange(of: hub.groupNameToFocus, initial: true) {
          guard let id = hub.groupNameToFocus else { return }
          hub.groupNameToFocus = nil
          Task {
            proxy.scrollTo(id, anchor: .top)
            focusedGroup = id
            // Asked for from the grid, the editor is still being pushed in, and the List drops a
            // scroll made during the push: the focused field stayed off-screen.
            try? await Task.sleep(for: .seconds(0.3))
            proxy.scrollTo(id, anchor: .top)
          }
        }
      }
    }
    .onChange(of: focusedGroup) { hub.commitGroupName() }
    // A display plugged in or out shows in the target display pickers.
    .onReceive(
      NotificationCenter.default.publisher(
        for: NSApplication.didChangeScreenParametersNotification)
    ) { _ in
      displays = Display.connected()
    }
    .sheet(item: $hub.editingApp) { item in
      if case .app(let app) = item.kind {
        AppItemSheet(app: app) { updated in
          // Only what the sheet edits: a frame saved while it was open stays.
          workspace.updateItem(item.id) {
            guard case .app(var current) = $0.kind else { return }
            current.opens = updated.opens
            current.note = updated.note
            $0.kind = .app(current)
          }
        }
      }
    }
    .sheet(
      isPresented: Binding(
        get: { hub.addingTabTo != nil }, set: { if !$0 { hub.addingTabTo = nil } })
    ) {
      if let group = hub.addingTabTo {
        TabSheet { workspace.add([Item(kind: .tab($0))], to: group) }
      }
    }
    .confirmationDialog(
      // Verbatim: a group name never goes through a localized string, which reads Markdown.
      Text(verbatim: "Delete “\(hub.pendingGroupDeletion?.name ?? "")”?"),
      isPresented: Binding(
        get: { hub.pendingGroupDeletion != nil },
        set: { if !$0 { hub.pendingGroupDeletion = nil } }),
      presenting: hub.pendingGroupDeletion
    ) { group in
      Button("Delete Group", role: .destructive) { hub.deleteGroup(group.id) }
    } message: { group in
      Text(verbatim: "Its items move to “\(workspace.heir(of: group.id)?.name ?? "")”.")
    }
  }

  @ViewBuilder private func groupSections(_ group: LaunchGroup) -> some View {
    Section {
      appsGrid(group)
        .listRowSeparator(.hidden)
        .movesDroppedItems(to: group.id, in: $workspace)
        .id(group.id)
    } header: {
      VStack(alignment: .leading, spacing: 0) {
        if isGrouped { groupHeader(group) }
        sectionHeader("Native macOS Apps", symbol: "square.grid.2x2", count: group.apps.count) {
          Button("Add App", systemImage: "plus") { hub.addApps(to: group.id) }
        }
      }
      .movesDroppedItems(to: group.id, in: $workspace)
    }

    Section {
      if group.tabs.isEmpty {
        Text("No tabs yet. Add the pages this workspace opens.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
          .listRowSeparator(.hidden)
          .movesDroppedItems(to: group.id, in: $workspace)
      }
      ForEach(group.tabs, id: \.item.id) { item, tab in
        TabRow(
          tab: tab, isEnabled: enabledBinding(item), problem: hub.openFailures[item.id],
          remove: { remove(item) }
        )
        .listRowSeparatorTint(Color(.outlineVariant))
        .contextMenu { moveToGroupMenu(item, from: group) }
        // A drag that leaves this group's tabs carries the item's id to the group it lands on.
        .itemProvider { NSItemProvider(object: item.id.uuidString as NSString) }
      }
      .onMove { source, destination in
        workspace.updateGroup(group.id) { $0.moveTabs(fromOffsets: source, toOffset: destination) }
      }
      .onInsert(of: [.plainText]) { _, providers in
        moveDroppedItems(providers, to: group.id)
      }
    } header: {
      sectionHeader("Tabs", symbol: "globe", count: group.tabs.count) {
        Button("Add Tab", systemImage: "plus") { hub.addingTabTo = group.id }
      }
      .movesDroppedItems(to: group.id, in: $workspace)
    }
  }

  private func groupHeader(_ group: LaunchGroup) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      // As wide as the name, so the count follows it; a hidden Text sizes it, since a field's
      // own ideal width ignores its text. The Text truncates where the pane runs out, and the
      // field scrolls its text inside that width.
      Text(shownName(group).isEmpty ? "Group Name" : shownName(group))
        .font(.titleLg)
        .lineLimit(1)
        .padding(.trailing, 4)
        .hidden()
        .overlay {
          TextField(
            "Group Name",
            text: Binding(get: { shownName(group) }, set: { hub.groupNameDraft = (group.id, $0) })
          )
          .textFieldStyle(.plain)
          .font(.titleLg)
          .foregroundStyle(Color(.neutralText))
          .focused($focusedGroup, equals: group.id)
          .onSubmit(hub.commitGroupName)
          .onExitCommand { hub.groupNameDraft = nil }
        }
        // Ahead of the target display picker, which truncates a long display name instead.
        .layoutPriority(1)
      Group {
        if group.items.isEmpty {
          Text("No items")
        } else {
          Text("^[\(group.items.count) item](inflect: true)")
        }
      }
      .font(.monoSm)
      .foregroundStyle(Color(.onSurfaceVariant))
      .fixedSize()
      Spacer()
      targetDisplayPicker(group)
      Button("Launch Group") { hub.open(workspace, group: group.id) }
        .buttonStyle(SecondaryButtonStyle())
        .fixedSize()
        .disabled(!group.items.contains(where: \.isEnabled))
        .help(
          group.items.contains(where: \.isEnabled)
            ? "Open this group’s apps and tabs" : "Turn on an app or tab in this group to open")
    }
    .padding(.top, group.id == workspace.groups.first?.id ? 8 : 24)
    .padding(.bottom, 4)
    .overlay(alignment: .bottom) { Color(.outlineVariant).frame(height: 1) }
    .contentShape(.rect)
    .contextMenu { GroupCommands(group: group, workspace: workspace, hub: hub) }
  }

  private func targetDisplayPicker(_ group: LaunchGroup) -> some View {
    let choices = Display.pickerChoices(target: group.display, connected: displays)
    return HStack(spacing: 4) {
      Image(systemName: "display")
        .foregroundStyle(Color(.onSurfaceVariant))
        .accessibilityHidden(true)
      // Tagged by UUID: two displays can share a name, and a saved name can be out of date.
      Picker(
        "Target Display",
        selection: Binding(
          get: { group.display?.id },
          set: { id in
            workspace.updateGroup(group.id) { updated in
              updated.display = choices.first { $0.display.id == id }?.display
            }
          })
      ) {
        Text("Any Display").tag(UUID?.none)
        ForEach(choices, id: \.display.id) { choice in
          Text(verbatim: choice.label).tag(UUID?.some(choice.display.id))
        }
      }
      .labelsHidden()
      // Room for "Built-in Retina Display" when a long group name takes the rest of the row.
      .frame(minWidth: 180)
    }
  }

  /// The name as typed while the field holds a draft, otherwise the saved one.
  private func shownName(_ group: LaunchGroup) -> String {
    if let draft = hub.groupNameDraft, draft.group == group.id { return draft.name }
    return group.name
  }

  @ViewBuilder private func moveToGroupMenu(_ item: Item, from group: LaunchGroup) -> some View {
    if isGrouped {
      Menu("Move to Group") {
        ForEach(workspace.groups.filter { $0.id != group.id }) { other in
          Button(other.name) { workspace.moveItem(item.id, to: other.id) }
        }
      }
    }
  }

  private func moveDroppedItems(_ providers: [NSItemProvider], to group: LaunchGroup.ID) {
    for provider in providers {
      _ = provider.loadObject(ofClass: NSString.self) { string, _ in
        guard let string = string as? String, let id = UUID(uuidString: string) else { return }
        Task { @MainActor in workspace.moveItem(id, to: group) }
      }
    }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: 16) {
      IconPicker(icon: $workspace.icon, size: 56)
      VStack(alignment: .leading, spacing: 4) {
        TextField("Workspace Name", text: $hub.nameDraft)
          .textFieldStyle(.plain)
          .font(.headlineLg)
          .foregroundStyle(Color(.neutralText))
          .focused($isNameFocused)
          .onSubmit { hub.commitName() }
          .onChange(of: isNameFocused) { if !isNameFocused { hub.commitName() } }
        if let nameError = hub.nameError {
          Label(nameError.message, systemImage: "exclamationmark.circle")
            .font(.bodySm)
            .foregroundStyle(Color(.error))
        } else {
          summary
            .font(.monoSm)
            .foregroundStyle(Color(.onSurfaceVariant))
        }
      }
      Spacer()
      HStack(spacing: 8) {
        Button("Duplicate") { hub.duplicate(workspace) }
          .buttonStyle(SecondaryButtonStyle())
          .fixedSize()
        Button("Open Workspace", systemImage: "arrow.up.forward.app") { hub.open(workspace) }
          .buttonStyle(PrimaryButtonStyle())
          .fixedSize()
          .disabled(!workspace.items.contains(where: \.isEnabled))
          .help(
            workspace.items.contains(where: \.isEnabled)
              ? "Open this workspace’s apps and tabs (⌘O)" : "Turn on an app or tab to open")
      }
    }
  }

  private var settingCards: some View {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 240), spacing: 14, alignment: .top)], spacing: 14
    ) {
      BrowserProfileCard(browserProfile: $workspace.browserProfile, hub: hub)
      HStack(alignment: .firstTextBaseline) {
        Text("Hotkey").font(.titleMd).foregroundStyle(Color(.neutralText))
        Spacer()
        HotkeyRecorder(
          owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey, hub: hub)
      }
      .padding(12)
      .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      SwitchBehaviorCard(switchBehavior: $workspace.switchBehavior, hub: hub)
      WindowLayoutCard(workspace: workspace, hub: hub)
    }
  }

  private var summary: Text {
    let enabled = workspace.apps.filter(\.item.isEnabled).count
    return Text(
      "\(enabled) of ^[\(workspace.apps.count) app](inflect: true) enabled · ^[\(workspace.tabs.count) tab](inflect: true)"
    )
  }

  private func appsGrid(_ group: LaunchGroup) -> some View {
    Group {
      if group.apps.isEmpty {
        Text("No apps yet. Add the apps this workspace opens.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        LazyVGrid(
          columns: [
            GridItem(.flexible(), spacing: 12, alignment: .top),
            GridItem(.flexible(), alignment: .top),
          ], spacing: 12
        ) {
          ForEach(group.apps, id: \.item.id) { item, app in
            AppCard(
              app: app, isEnabled: enabledBinding(item), problem: hub.openFailures[item.id],
              edit: { hub.editingApp = item }, remove: { remove(item) }
            )
            .contextMenu { moveToGroupMenu(item, from: group) }
            .draggable(item.id.uuidString)
          }
        }
      }
    }
  }

  private func sectionHeader(
    _ title: String, symbol: String, count: Int, @ViewBuilder action: () -> some View
  ) -> some View {
    HStack(spacing: 8) {
      Image(systemName: symbol)
      Text(title).font(.titleLg)
      Text("\(count)").font(.monoSm).foregroundStyle(Color(.onSurfaceVariant))
      Spacer()
      action()
        .buttonStyle(ChipButtonStyle())
    }
    .foregroundStyle(Color(.neutralText))
    .padding(.vertical, 8)
  }

  private func enabledBinding(_ item: Item) -> Binding<Bool> {
    Binding(
      get: { item.isEnabled },
      set: { isEnabled in
        workspace.updateItem(item.id) { $0.isEnabled = isEnabled }
      })
  }

  private func remove(_ item: Item) {
    for group in workspace.groups.indices {
      workspace.groups[group].items.removeAll { $0.id == item.id }
    }
  }
}

private struct TabRow: View {
  let tab: TabItem
  @Binding var isEnabled: Bool
  let problem: String?
  let remove: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "line.3.horizontal")
        .foregroundStyle(Color(.outline))
        .help("Drag to reorder")
      VStack(alignment: .leading, spacing: 2) {
        Text(tab.title).font(.titleMd).foregroundStyle(Color(.neutralText))
        if let problem {
          OpenProblem(message: problem)
        } else {
          Text(tab.url.displayAddress).font(.monoSm).foregroundStyle(Color(.onSurfaceVariant))
            .truncationMode(.middle)
        }
      }
      .lineLimit(1)
      .opacity(isEnabled ? 1 : 0.5)
      Spacer()
      Toggle("Open \(tab.title)", isOn: $isEnabled)
        .toggleStyle(.checkbox)
        .tint(Color(.primary))
        .labelsHidden()
        .help(isEnabled ? "Opens with the workspace" : "Skipped when the workspace opens")
      Button("Remove \(tab.title)", systemImage: "trash", action: remove)
        .labelStyle(.iconOnly)
        .buttonStyle(IconButtonStyle())
        .help("Remove")
    }
    .padding(.vertical, 6)
  }
}

/// A group's Rename, Move Up, Move Down and Delete Group…, for its header's context menu and the
/// Workspace menu.
struct GroupCommands: View {
  let group: LaunchGroup
  let workspace: Workspace
  let hub: Hub

  var body: some View {
    Button("Rename") { hub.groupNameToFocus = group.id }
    Button("Move Up") { hub.moveGroup(group.id, by: -1) }
      .disabled(group.id == workspace.groups.first?.id)
    Button("Move Down") { hub.moveGroup(group.id, by: 1) }
      .disabled(group.id == workspace.groups.last?.id)
    Button("Delete Group…", role: .destructive) { hub.requestGroupDeletion(group) }
  }
}

extension View {
  /// Takes an app card or tab row dragged from another group, moving it to the end of `group`.
  fileprivate func movesDroppedItems(
    to group: LaunchGroup.ID, in workspace: Binding<Workspace>
  ) -> some View {
    dropDestination(for: String.self) { ids, _ in
      for id in ids.compactMap(UUID.init(uuidString:)) {
        workspace.wrappedValue.moveItem(id, to: group)
      }
      return true
    }
  }
}
