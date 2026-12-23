import SwiftUI

/// One launch group in the editor: its header (with two or more groups), its apps in two columns,
/// its tabs, and the Add buttons. With one group the card has no header (record 0009).
struct LaunchGroupCard: View {
  let group: LaunchGroup
  @Binding var workspace: Workspace
  let hub: Hub
  let displays: [Display]
  /// Keyed by the tab's address.
  let favicons: [String: NSImage]
  var focusedGroup: FocusState<LaunchGroup.ID?>.Binding
  var reviewedItem: AccessibilityFocusState<Item.ID?>.Binding

  private var isGrouped: Bool { workspace.groups.count > 1 }
  private var failures: [Item.ID: String] { hub.failures(in: workspace) }
  /// Asked for once per group, beside its tabs.
  private var needsProfile: Bool {
    workspace.needsBrowserProfile && group.tabs.contains(where: \.item.isEnabled)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if isGrouped {
        header.padding(.bottom, 8)
      }
      apps
      tabs
      Divider()
      HStack(spacing: 16) {
        Button("Add App…", systemImage: "plus") { hub.addApps(to: group.id) }
        Button("Add Tab…", systemImage: "plus") { hub.addingTabTo = group.id }
      }
      .buttonStyle(.borderless)
      .foregroundStyle(.secondaryText)
      .padding(.top, 10)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(EdgeInsets(top: 14, leading: 16, bottom: 10, trailing: 16))
    .cardBackground(cornerRadius: 16)
    // An app or tab dragged from another group anywhere on the card moves to the end of this one.
    .dropDestination(for: String.self) { ids, _ in
      for id in ids.compactMap(UUID.init(uuidString:)) { workspace.moveItem(id, to: group.id) }
      return true
    }
  }

  private var header: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      // As wide as the name, so the count follows it; a hidden Text sizes it, since a field's
      // own ideal width ignores its text. The Text truncates where the card runs out, and the
      // field scrolls its text inside that width.
      Text(shownName.isEmpty ? "Group Name" : shownName)
        .font(.title2.weight(.semibold))
        .lineLimit(1)
        .padding(.trailing, 4)
        .hidden()
        // The text's line is 1 pt shorter than the field's.
        .overlay(alignment: .top) {
          NameField(
            name: Binding(get: { shownName }, set: { hub.groupNameDraft = (group.id, $0) }),
            font: .groupName, placeholder: String(localized: "Group Name"),
            commit: hub.commitGroupName, cancel: { hub.groupNameDraft = nil }
          )
          .focused(focusedGroup, equals: group.id)
          // The card's own arrow would reach over the AppKit field.
          .pointerStyle(.horizontalText)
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
      .font(.callout)
      .monospacedDigit()
      .foregroundStyle(.secondaryText)
      .fixedSize()
      Spacer()
      targetDisplayPicker
      Button("Launch Group", systemImage: "play.fill") { hub.open(workspace, group: group.id) }
        .buttonStyle(.bordered)
        .fixedSize()
        .disabled(!canLaunch)
        .help(
          canLaunch
            ? "Open this group’s apps and tabs" : "Turn on an app or tab in this group to open")
    }
    .contentShape(.rect)
    .contextMenu { GroupCommands(group: group, workspace: workspace, hub: hub) }
  }

  private var canLaunch: Bool { group.items.contains(where: \.isEnabled) }

  private var targetDisplayPicker: some View {
    let choices = Display.pickerChoices(target: group.display, connected: displays)
    return HStack(spacing: 4) {
      Image(systemName: "display")
        .foregroundStyle(.secondaryText)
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
      .frame(minWidth: 140, maxWidth: 200)
    }
  }

  /// The name as typed while the field holds a draft, otherwise the saved one.
  private var shownName: String {
    if let draft = hub.groupNameDraft, draft.group == group.id { return draft.name }
    return group.name
  }

  @ViewBuilder private var apps: some View {
    if group.apps.isEmpty {
      Text("No apps yet. Add the apps this workspace opens.")
        .font(.callout)
        .foregroundStyle(.secondaryText)
        .padding(.vertical, 8)
    } else {
      LazyVGrid(
        columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 0
      ) {
        ForEach(group.apps, id: \.item.id) { item, app in
          AppRow(
            app: app, isEnabled: enabledBinding(item), problem: problem(of: item),
            edit: { hub.editingApp = item }
          ) {
            itemMenu(item, among: group.apps.map(\.item.id))
          }
          .draggable(item.id.uuidString)
          .id(item.id)
        }
      }
      .padding(.bottom, 4)
    }
  }

  @ViewBuilder private var tabs: some View {
    if group.tabs.isEmpty {
      Divider()
      Text("No tabs yet. Add the pages this workspace opens.")
        .font(.callout)
        .foregroundStyle(.secondaryText)
        .padding(.vertical, 8)
    }
    if needsProfile {
      Divider()
      HStack(spacing: 12) {
        Label(BrowserProfileCard.missingMessage, systemImage: "exclamationmark.triangle")
          .font(.callout)
          .labelStyle(.warning)
          .frame(maxWidth: .infinity, alignment: .leading)
        Button("Choose Profile…") { hub.reveal = .setting(.browserProfile) }
          .buttonStyle(.bordered)
      }
      .padding(.vertical, 8)
    }
    ForEach(group.tabs, id: \.item.id) { item, tab in
      Divider()
      TabRow(
        tab: tab, favicon: favicons[tab.url.absoluteString], isEnabled: enabledBinding(item),
        // The line above the tabs says it once for all of them.
        problem: needsProfile ? nil : problem(of: item)
      ) {
        itemMenu(item, among: group.tabs.map(\.item.id))
      }
      .draggable(item.id.uuidString)
      .dropDestination(for: String.self) { ids, _ in
        for id in ids.compactMap(UUID.init(uuidString:)) {
          workspace.dropItem(id, onTab: item.id)
        }
        return true
      }
      .id(item.id)
    }
  }

  /// The row's ⋯ menu and context menu. `kind` lists the group's items of the row's kind, in
  /// order, which Move Up and Move Down step through.
  @ViewBuilder private func itemMenu(_ item: Item, among kind: [Item.ID]) -> some View {
    if case .app = item.kind {
      Button("Edit…") { hub.editingApp = item }
    }
    if isGrouped {
      Menu("Move to Group") {
        ForEach(workspace.groups.filter { $0.id != group.id }) { other in
          Button(other.name) { workspace.moveItem(item.id, to: other.id) }
        }
      }
    }
    Button("Move Up") { workspace.updateGroup(group.id) { $0.moveItem(item.id, by: -1) } }
      .disabled(kind.first == item.id)
    Button("Move Down") { workspace.updateGroup(group.id) { $0.moveItem(item.id, by: 1) } }
      .disabled(kind.last == item.id)
    Divider()
    Button("Remove", role: .destructive) {
      workspace.updateGroup(group.id) { $0.items.removeAll { $0.id == item.id } }
    }
  }

  private func problem(of item: Item) -> ItemProblem? {
    failures[item.id].map {
      ItemProblem(message: $0, item: item.id, reviewedItem: reviewedItem)
    }
  }

  private func enabledBinding(_ item: Item) -> Binding<Bool> {
    Binding(
      get: { item.isEnabled },
      set: { isEnabled in
        workspace.updateItem(item.id) { $0.isEnabled = isEnabled }
      })
  }
}

/// One app in a group card. A click outside its checkbox and ⋯ opens its Edit sheet.
private struct AppRow<Menu: View>: View {
  let app: AppItem
  @Binding var isEnabled: Bool
  let problem: ItemProblem?
  let edit: () -> Void
  @ViewBuilder let menu: Menu

  var body: some View {
    HStack(spacing: 10) {
      ItemCheckbox(name: app.name, isEnabled: $isEnabled)
      Button(action: edit) {
        HStack(spacing: 10) {
          AppIcon(url: app.url, size: 32)
          VStack(alignment: .leading, spacing: 1) {
            Text(app.name)
            if let problem {
              problem.line
            } else {
              Text(detail).font(.subheadline).foregroundStyle(.secondaryText)
            }
          }
          .lineLimit(1)
          Spacer(minLength: 0)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .help("Edit what \(app.name) opens")
      .opacity(isEnabled ? 1 : 0.5)
      problem?.mark
      ItemMenu(name: app.name) { menu }
    }
    .frame(height: 48)
    .contextMenu { menu }
  }

  private var detail: String {
    if !app.opens.isEmpty { return app.opens.map(\.displayName).joined(separator: ", ") }
    let note = app.note.trimmingCharacters(in: .whitespacesAndNewlines)
    return note.isEmpty ? "Opens on its own" : note
  }
}

/// One tab in a group card, on its own line under the apps.
private struct TabRow<Menu: View>: View {
  let tab: TabItem
  let favicon: NSImage?
  @Binding var isEnabled: Bool
  let problem: ItemProblem?
  @ViewBuilder let menu: Menu

  /// The title, or the address for a tab saved with a blank title.
  private var name: String { isUntitled ? tab.url.displayAddress : tab.title }
  private var isUntitled: Bool { tab.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  var body: some View {
    HStack(spacing: 10) {
      ItemCheckbox(name: name, isEnabled: $isEnabled)
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        // Centred in the apps' icon column.
        FaviconImage(image: favicon)
          .font(.system(size: 14))
          .frame(width: 32)
          .accessibilityHidden(true)
        // No priority over the address: a long title and a long address share the row, so
        // neither shrinks to a stub.
        if !isUntitled { Text(tab.title) }
        if let problem {
          problem.line
        } else {
          Text(tab.url.displayAddress)
            .font(.subheadline)
            .foregroundStyle(.secondaryText)
            .truncationMode(.middle)
        }
        Spacer(minLength: 0)
      }
      .lineLimit(1)
      .opacity(isEnabled ? 1 : 0.5)
      problem?.mark
      ItemMenu(name: name) { menu }
    }
    .frame(height: 32)
    .contentShape(.rect)
    .contextMenu { menu }
  }
}

private struct ItemCheckbox: View {
  let name: String
  @Binding var isEnabled: Bool

  var body: some View {
    Toggle("Open \(name)", isOn: $isEnabled)
      .toggleStyle(.checkbox)
      .labelsHidden()
      .help(isEnabled ? "Opens with the workspace" : "Skipped when the workspace opens")
  }
}

private struct ItemMenu<Content: View>: View {
  let name: String
  @ViewBuilder let content: Content

  var body: some View {
    Menu {
      content
    } label: {
      Image(systemName: "ellipsis")
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.hidden)
    .fixedSize()
    .foregroundStyle(.secondary)
    .help("More")
    .accessibilityLabel(Text(verbatim: "More for \(name)"))
  }
}

/// Why an item didn't open when its workspace last did.
private struct ItemProblem {
  let message: String
  let item: Item.ID
  let reviewedItem: AccessibilityFocusState<Item.ID?>.Binding

  /// The reason in place of the row's secondary line, cut when it doesn't fit. VoiceOver reads the
  /// mark's.
  var line: some View {
    Text(verbatim: message)
      .font(.subheadline)
      .foregroundStyle(Color(nsColor: StatusLabelStyle.error.textColor))
      .accessibilityHidden(true)
  }

  var mark: some View {
    Image(systemName: "exclamationmark.circle")
      .foregroundStyle(.red)
      .help(message)
      .accessibilityLabel(Text(verbatim: message))
      .accessibilityFocused(reviewedItem, equals: item)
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
