import SwiftUI

struct HubView: View {
  @Bindable var hub: Hub

  @State private var isInspectorPresented = true

  var body: some View {
    NavigationSplitView {
      sidebar
        .navigationSplitViewColumnWidth(256)
    } detail: {
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.neutralBg))
        .safeAreaInset(edge: .top, spacing: 0) {
          if let problem = hub.store.problem {
            ProblemBanner(problem: problem) { hub.store.problem = nil }
          }
        }
        .inspector(isPresented: $isInspectorPresented) {
          inspector
            .inspectorColumnWidth(288)
        }
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("New Workspace", systemImage: "plus") { hub.isCreatingWorkspace = true }
          .help("New Workspace (⌘N)")
      }
      ToolbarItem(placement: .primaryAction) {
        Button(
          isInspectorPresented ? "Hide Inspector" : "Show Inspector", systemImage: "sidebar.right"
        ) { isInspectorPresented.toggle() }
        .help(isInspectorPresented ? "Hide Inspector" : "Show Inspector")
      }
    }
    .overlay(alignment: .bottomTrailing) {
      if let toast = hub.toast {
        OpenToastView(toast: toast)
          .padding(24)
          .transition(.move(edge: .bottom).combined(with: .opacity))
          .task(id: toast.id) {
            // A newer toast cancels this wait; only an uncancelled one dismisses.
            if (try? await Task.sleep(for: .seconds(3))) != nil { hub.toast = nil }
          }
      }
    }
    .animation(.easeOut(duration: 0.18), value: hub.toast?.id)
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
    // The editor's header needs about 640 for the name field to keep about 200 beside Duplicate
    // and Open Workspace; the inspector adds its 288.
    .frame(minWidth: isInspectorPresented ? 1184 : 896, minHeight: 520)
    // AppKit focuses the name field when the window opens, with its text selected: a stray key
    // would replace the name, and quitting saves it. The window isn't key yet when the app opens
    // in the background, so it's found by the Window scene's id, not as the key window.
    .onAppear {
      NSApp.windows.first { $0.identifier?.rawValue == "hub" }?.makeFirstResponder(nil)
    }
  }

  @ViewBuilder private var inspector: some View {
    if let workspace = hub.selectedWorkspace {
      ScrollView {
        BrowserProfileCard(browserProfile: hub.binding(for: workspace).browserProfile)
          .padding(16)
      }
      .background(Color(.surfaceContainerLow))
    } else {
      Color(.surfaceContainerLow)
    }
  }

  private var sidebar: some View {
    // Buttons rather than List selection: the system highlight fills the row with the user's
    // accent colour, and DESIGN.md marks the selected row with a border and primary text.
    ScrollViewReader { proxy in
      List {
        Section {
          ForEach(hub.store.workspaces) { workspace in
            SidebarRow(workspace: workspace, isSelected: hub.selection == workspace.id) {
              hub.selection = workspace.id
            }
            .listRowInsets(EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8))
            .contextMenu {
              Button("Duplicate") { hub.duplicate(workspace) }
              Button("Delete…", role: .destructive) { hub.requestDeletion(of: workspace) }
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
      // A duplicate or a new workspace is selected at the bottom, maybe out of view.
      .onChange(of: hub.selection) { if let id = hub.selection { proxy.scrollTo(id) } }
      .scrollContentBackground(.hidden)
      .background(Color(.surfaceContainerLow))
    }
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
  let isSelected: Bool
  let select: () -> Void

  @State private var isHovered = false

  var body: some View {
    Button(action: select) {
      HStack(spacing: 8) {
        Image(systemName: workspace.icon)
          .frame(width: 20)
        VStack(alignment: .leading, spacing: 2) {
          Text(workspace.name).font(.titleMd).lineLimit(1)
          Text(
            "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
          )
          .font(.monoSm)
          .foregroundStyle(Color(.onSurfaceVariant))
        }
        Spacer(minLength: 0)
      }
      .foregroundStyle(Color(isSelected ? .primary : .neutralText))
      .padding(8)
      .contentShape(.rect)
      .background(
        isSelected ? Color(.surfaceContainerLowest) : isHovered ? Color(.surfaceContainer) : .clear,
        in: .rect(cornerRadius: 6)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 6)
          .strokeBorder(isSelected ? Color(.outlineVariant) : .clear)
      )
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

private struct OpenToastView: View {
  let toast: Hub.OpenToast

  var body: some View {
    // Inverse surface: the window's text and background colours swapped.
    Label {
      Text(message)
    } icon: {
      Image(systemName: toast.failed.isEmpty ? "arrow.up.forward.app" : "exclamationmark.triangle")
    }
    .font(.bodySm)
    .foregroundStyle(Color(.neutralBg))
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(Color(.neutralText), in: .rect(cornerRadius: 6))
    .onAppear { AccessibilityNotification.Announcement(message).post() }
    // Failures arrive after the toast appears and change what it says.
    .onChange(of: message) { AccessibilityNotification.Announcement(message).post() }
  }

  private var message: AttributedString {
    if toast.openingApps + toast.openingTabs == 0 {
      AttributedString(
        localized:
          "Couldn’t open \(toast.workspace) · ^[\(toast.failed.count) item](inflect: true) failed")
    } else if toast.failed.isEmpty {
      AttributedString(
        localized:
          "Opening \(toast.workspace) · ^[\(toast.openingApps) app](inflect: true), ^[\(toast.openingTabs) tab](inflect: true)"
      )
    } else {
      AttributedString(
        localized:
          "Opening \(toast.workspace) · ^[\(toast.openingApps) app](inflect: true), ^[\(toast.openingTabs) tab](inflect: true) · ^[\(toast.failed.count) item](inflect: true) failed"
      )
    }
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
        .buttonStyle(IconButtonStyle())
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
