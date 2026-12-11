import SwiftUI

/// The hub's content pane for one workspace. The hub gives it a fresh identity per workspace,
/// so the name draft never carries over.
struct WorkspaceEditor: View {
  @Binding var workspace: Workspace
  let hub: Hub

  @State private var draftName: String
  @State private var nameError: Workspace.NameError?
  @FocusState private var isNameFocused: Bool
  @State private var editingApp: Item?
  @State private var isAddingTab = false

  init(workspace: Binding<Workspace>, hub: Hub) {
    _workspace = workspace
    self.hub = hub
    _draftName = State(initialValue: workspace.wrappedValue.name)
  }

  var body: some View {
    // The header sits outside the List: inside it, Return hands focus to the list, and a
    // refused name could not be retyped without clicking the field again.
    VStack(spacing: 0) {
      header
        .padding([.horizontal, .top], 24)
        .padding(.bottom, 8)
      List {
        Section {
          appsGrid.listRowSeparator(.hidden)
        } header: {
          sectionHeader("Native macOS Apps", symbol: "square.grid.2x2", count: workspace.apps.count)
          {
            Button("Add App", systemImage: "plus") { addApps() }
          }
        }

        Section {
          if workspace.tabs.isEmpty {
            Text("No tabs yet. Add the pages this workspace opens.")
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
              .listRowSeparator(.hidden)
          }
          ForEach(workspace.tabs, id: \.item.id) { item, tab in
            TabRow(
              tab: tab, isEnabled: enabledBinding(item),
              remove: { remove(item) }
            )
            .listRowSeparatorTint(Color(.outlineVariant))
          }
          .onMove { workspace.moveTabs(fromOffsets: $0, toOffset: $1) }
        } header: {
          sectionHeader("Tabs", symbol: "globe", count: workspace.tabs.count) {
            Button("Add Tab", systemImage: "plus") { isAddingTab = true }
          }
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .padding(.horizontal, 16)
    }
    .sheet(item: $editingApp) { item in
      if case .app(let app) = item.kind {
        AppItemSheet(app: app) { updated in
          if let index = workspace.items.firstIndex(where: { $0.id == item.id }) {
            workspace.items[index].kind = .app(updated)
          }
        }
      }
    }
    // Selecting another workspace replaces this view without taking focus from the field.
    .onDisappear(perform: commitName)
    .sheet(isPresented: $isAddingTab) {
      TabSheet { workspace.items.append(Item(kind: .tab($0))) }
    }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: 16) {
      IconPicker(icon: $workspace.icon, size: 56)
      VStack(alignment: .leading, spacing: 4) {
        TextField("Workspace Name", text: $draftName)
          .textFieldStyle(.plain)
          .font(.headlineLg)
          .foregroundStyle(Color(.neutralText))
          .focused($isNameFocused)
          .onSubmit(commitName)
          .onChange(of: isNameFocused) { if !isNameFocused { commitName() } }
          .onChange(of: draftName) { nameError = nil }
        if let nameError {
          Label(nameError.message, systemImage: "exclamationmark.circle")
            .font(.bodySm)
            .foregroundStyle(Color(.error))
        } else {
          Text(summary)
            .font(.bodySm)
            .foregroundStyle(Color(.onSurfaceVariant))
        }
      }
      Spacer()
      Button("Duplicate") { hub.duplicate(workspace) }
    }
  }

  private var summary: String {
    let enabled = workspace.apps.filter(\.item.isEnabled).count
    let tabs = workspace.tabs.count
    return
      "\(enabled) of \(workspace.apps.count) apps enabled · \(tabs) \(tabs == 1 ? "tab" : "tabs")"
  }

  private var appsGrid: some View {
    Group {
      if workspace.apps.isEmpty {
        Text("No apps yet. Add the apps this workspace opens.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        LazyVGrid(
          columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12
        ) {
          ForEach(workspace.apps, id: \.item.id) { item, app in
            AppCard(
              app: app, isEnabled: enabledBinding(item),
              edit: { editingApp = item }, remove: { remove(item) })
          }
        }
      }
    }
    .padding(.bottom, 24)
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
        .buttonStyle(.bordered)
    }
    .foregroundStyle(Color(.neutralText))
    .padding(.vertical, 8)
  }

  private func commitName() {
    switch Workspace.validatedName(draftName, excluding: workspace.id, among: hub.store.workspaces)
    {
    case .success(let name):
      draftName = name
      if workspace.name != name { workspace.name = name }
    case .failure(let error):
      nameError = error
    }
  }

  private func enabledBinding(_ item: Item) -> Binding<Bool> {
    Binding(
      get: { item.isEnabled },
      set: { isEnabled in
        if let index = workspace.items.firstIndex(where: { $0.id == item.id }) {
          workspace.items[index].isEnabled = isEnabled
        }
      })
  }

  private func remove(_ item: Item) {
    workspace.items.removeAll { $0.id == item.id }
  }

  private func addApps() {
    workspace.items += AppItem.chooseFromApplications().map { Item(kind: .app($0)) }
  }
}

private struct TabRow: View {
  let tab: TabItem
  @Binding var isEnabled: Bool
  let remove: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "line.3.horizontal")
        .foregroundStyle(Color(.outline))
        .help("Drag to reorder")
      VStack(alignment: .leading, spacing: 2) {
        Text(tab.title).font(.titleMd).foregroundStyle(Color(.neutralText))
        Text(tab.url.absoluteString).font(.monoSm).foregroundStyle(Color(.onSurfaceVariant))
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
        .buttonStyle(.borderless)
        .help("Remove")
    }
    .padding(.vertical, 6)
  }
}
