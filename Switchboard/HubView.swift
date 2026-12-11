import SwiftUI

struct HubView: View {
  @Bindable var hub: Hub

  var body: some View {
    NavigationSplitView {
      sidebar
        .navigationSplitViewColumnWidth(256)
    } detail: {
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.neutralBg))
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      if let problem = hub.store.problem {
        ProblemBanner(problem: problem) { hub.store.problem = nil }
      }
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("New Workspace", systemImage: "plus") { hub.isCreatingWorkspace = true }
          .help("New Workspace (⌘N)")
      }
    }
    .sheet(isPresented: $hub.isCreatingWorkspace) {
      NewWorkspaceSheet(hub: hub)
    }
    .confirmationDialog(
      "Delete “\(hub.pendingDeletion?.name ?? "")”?",
      isPresented: Binding(
        get: { hub.pendingDeletion != nil }, set: { if !$0 { hub.pendingDeletion = nil } }),
      presenting: hub.pendingDeletion
    ) { workspace in
      Button("Delete Workspace", role: .destructive) { hub.delete(workspace) }
    } message: { _ in
      Text("Its apps and tabs are removed from Switchboard. The apps stay installed.")
    }
    .frame(minWidth: 800, minHeight: 520)
  }

  private var sidebar: some View {
    List(selection: $hub.selection) {
      Section {
        ForEach(hub.store.workspaces) { workspace in
          SidebarRow(workspace: workspace)
            .tag(workspace.id)
            .contextMenu {
              Button("Duplicate") { hub.duplicate(workspace) }
              Button("Delete…", role: .destructive) { hub.pendingDeletion = workspace }
            }
        }
      } header: {
        HStack {
          Text("WORKSPACES").font(.labelSm)
          Spacer()
          Text("\(hub.store.workspaces.count)").font(.monoSm)
        }
        .foregroundStyle(Color(.onSurfaceVariant))
      }
    }
    .scrollContentBackground(.hidden)
    .background(Color(.surfaceContainerLow))
  }

  @ViewBuilder private var detail: some View {
    if let workspace = hub.selectedWorkspace {
      WorkspaceEditor(workspace: hub.binding(for: workspace), hub: hub)
        .id(workspace.id)
    } else if hub.store.workspaces.isEmpty {
      ContentUnavailableView {
        Label("No Workspaces", systemImage: "square.stack.3d.up")
      } description: {
        Text("A workspace opens one job’s apps and tabs in one click.")
      } actions: {
        Button("New Workspace") { hub.isCreatingWorkspace = true }
          .buttonStyle(PrimaryButtonStyle())
      }
    } else {
      ContentUnavailableView("Select a Workspace", systemImage: "sidebar.left")
    }
  }
}

private struct SidebarRow: View {
  let workspace: Workspace

  var body: some View {
    Label {
      VStack(alignment: .leading, spacing: 2) {
        Text(workspace.name).font(.titleMd).lineLimit(1)
        Text(
          "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
        )
        .font(.monoSm)
        .foregroundStyle(Color(.onSurfaceVariant))
      }
    } icon: {
      Image(systemName: workspace.icon)
    }
    .padding(.vertical, 4)
  }
}

private struct ProblemBanner: View {
  let problem: WorkspaceStore.Problem
  let dismiss: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "exclamationmark.triangle")
        .foregroundStyle(Color(.warning))
      Text(message)
        .font(.bodySm)
        .foregroundStyle(Color(.neutralText))
        .frame(maxWidth: .infinity, alignment: .leading)
      if case .unreadable(let aside?) = problem {
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([aside]) }
      }
      Button("Dismiss", systemImage: "xmark", action: dismiss)
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .help("Dismiss")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(Color(.surfaceContainerHigh))
    .overlay(alignment: .bottom) { Color(.outlineVariant).frame(height: 1) }
  }

  private var message: String {
    switch problem {
    case .unreadable(let aside?):
      "Your workspaces file could not be read, so Switchboard started empty. The old file was kept as \(aside.lastPathComponent)."
    case .unreadable(nil):
      "Your workspaces file could not be read or moved aside. Changes you make now will replace it."
    case .saveFailed:
      "Your changes could not be saved. Check that ~/Library/Application Support/Switchboard is writable."
    }
  }
}
