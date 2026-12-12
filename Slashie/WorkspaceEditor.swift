import SwiftUI

/// The hub's content pane for one workspace.
struct WorkspaceEditor: View {
  @Binding var workspace: Workspace
  @Bindable var hub: Hub

  @FocusState private var isNameFocused: Bool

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
            Button("Add App", systemImage: "plus", action: hub.addApps)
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
              tab: tab, isEnabled: enabledBinding(item), problem: hub.openFailures[item.id],
              remove: { remove(item) }
            )
            .listRowSeparatorTint(Color(.outlineVariant))
          }
          .onMove { workspace.moveTabs(fromOffsets: $0, toOffset: $1) }
        } header: {
          sectionHeader("Tabs", symbol: "globe", count: workspace.tabs.count) {
            Button("Add Tab", systemImage: "plus") { hub.isAddingTab = true }
          }
        }
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .padding(.horizontal, 16)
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
    .sheet(isPresented: $hub.isAddingTab) {
      TabSheet { workspace.groups[0].items.append(Item(kind: .tab($0))) }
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
          .controlSize(.large)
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

  private var summary: Text {
    let enabled = workspace.apps.filter(\.item.isEnabled).count
    return Text(
      "\(enabled) of ^[\(workspace.apps.count) app](inflect: true) enabled · ^[\(workspace.tabs.count) tab](inflect: true)"
    )
  }

  private var appsGrid: some View {
    Group {
      if workspace.apps.isEmpty {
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
          ForEach(workspace.apps, id: \.item.id) { item, app in
            AppCard(
              app: app, isEnabled: enabledBinding(item), problem: hub.openFailures[item.id],
              edit: { hub.editingApp = item }, remove: { remove(item) })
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
