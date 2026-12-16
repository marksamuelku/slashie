import SwiftUI

struct HubView: View {
  @Bindable var hub: Hub
  @FocusState private var isSidebarFocused: Bool

  @State private var isInspectorPresented = true
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    NavigationSplitView {
      sidebar
        .navigationSplitViewColumnWidth(256)
    } detail: {
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        Button("New Workspace", systemImage: "plus") { hub.requestNewWorkspace() }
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
      // Nested: a toast slides in and out, and only fades when it moves to or from the panel.
      if let toast = hub.toast {
        ZStack {
          if !toast.floats {
            OpenToastView(toast: toast)
              .padding(24)
              .transition(.opacity)
          }
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
      }
    }
    // The toolbar's own background is a grey band that matches nothing below it; hidden, the
    // window shows through.
    .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    .animation(.easeOut(duration: 0.18), value: hub.toast?.id)
    // After the id's, so the id's wins when both change: a new toast or a dismissal still animates
    // under Reduce Motion.
    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: hub.toast?.floats)
    .sheet(isPresented: $hub.isCreatingWorkspace) {
      NewWorkspaceSheet(hub: hub)
    }
    .sheet(item: $hub.capture) { CaptureSheet(hub: hub, saveTo: $0.saveTo) }
    .confirmationDialog(
      // Verbatim: a workspace name never goes through a localized string, which reads Markdown.
      Text(verbatim: "Delete “\(hub.pendingDeletion?.name ?? "")”?"),
      isPresented: Binding(
        get: { hub.pendingDeletion != nil }, set: { if !$0 { hub.pendingDeletion = nil } }),
      presenting: hub.pendingDeletion
    ) { workspace in
      Button("Delete Workspace", role: .destructive) { hub.delete(workspace) }
    } message: { _ in
      Text("Its apps and tabs are removed from Slashie. The apps stay installed.")
    }
    .confirmationDialog(
      Text(verbatim: "Forget the window layout of “\(hub.pendingLayoutForget?.name ?? "")”?"),
      isPresented: Binding(
        get: { hub.pendingLayoutForget != nil },
        set: { if !$0 { hub.pendingLayoutForget = nil } }),
      presenting: hub.pendingLayoutForget
    ) { workspace in
      Button("Forget Layout", role: .destructive) { hub.forgetWindowLayout(of: workspace) }
    } message: { _ in
      Text("Its apps will open wherever they open on their own.")
    }
    // The editor's header needs about 640 for the name field to keep about 200 beside Duplicate
    // and Open Workspace; the inspector adds its 288.
    .frame(minWidth: isInspectorPresented ? 1184 : 896, minHeight: 520)
    // On the window, not the name field: Tab can take focus out with the name still refused, and
    // the sidebar then refuses every row. Outside the field the draft is saved or refused, so
    // reverting it is a no-op unless it was refused.
    .onExitCommand(perform: hub.revertName)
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
        VStack(alignment: .leading, spacing: 16) {
          HStack(alignment: .firstTextBaseline) {
            Text("Hotkey").font(.titleMd).foregroundStyle(Color(.neutralText))
            Spacer()
            // One per workspace: selecting another while it listens ends the recording, which
            // would otherwise land on the workspace it started for.
            HotkeyRecorder(
              owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey,
              hub: hub
            )
            .id(workspace.id)
          }
          .padding(12)
          .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
          .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
          BrowserProfileCard(browserProfile: hub.binding(for: workspace).browserProfile, hub: hub)
          WindowLayoutCard(workspace: workspace, hub: hub)
          SwitchBehaviorCard(
            switchBehavior: hub.binding(for: workspace).switchBehavior, hub: hub)
        }
        .padding(16)
      }
    } else {
      // Paints nothing, but holds the inspector's width: an empty inspector falls back to the
      // system's.
      Color.clear
    }
  }

  private var sidebar: some View {
    // Buttons rather than List selection: the system highlight fills the row with the user's
    // accent colour, and DESIGN.md marks the selected row with a border and primary text.
    ScrollViewReader { proxy in
      List {
        Section {
          ForEach(hub.store.workspaces) { workspace in
            SidebarRow(
              workspace: workspace, isSelected: hub.selection == workspace.id,
              isFocused: isSidebarFocused
            ) {
              // A refused name leaves focus in the name field, so the person can correct it there.
              if hub.select(workspace.id) { isSidebarFocused = true }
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
          // The section header ignores row insets; this lines it up with the rows' edges.
          .padding(.leading, 10)
          .padding(.trailing, 22)
          .id(Self.sidebarHeader)
        }
      }
      // The List is a focus stop of its own: .focusable() here adds a second stop the arrows miss.
      .focused($isSidebarFocused)
      .onKeyPress(keys: [.upArrow, .downArrow]) { press in
        hub.moveSelection(by: press.key == .upArrow ? -1 : 1)
        return .handled
      }
      // A duplicate or a new workspace is selected at the bottom, maybe out of view. The first
      // row scrolls to the header instead, or the header stays hidden under the title bar.
      .onChange(of: hub.selection) {
        guard let id = hub.selection else { return }
        if id == hub.store.workspaces.first?.id {
          proxy.scrollTo(Self.sidebarHeader)
        } else {
          proxy.scrollTo(id)
        }
      }
    }
  }

  private static let sidebarHeader = "sidebarHeader"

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
        Button("New Workspace") { hub.requestNewWorkspace() }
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
  /// The sidebar has keyboard focus. The selected row then shows the focus ring, since the
  /// List draws none of its own.
  let isFocused: Bool
  let select: () -> Void

  @State private var isHovered = false
  // Focus survives the window losing key status (another app in front, a sheet), but a native
  // ring only shows in the key window.
  @Environment(\.controlActiveState) private var controlActiveState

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
      .overlay(
        RoundedRectangle(cornerRadius: 8)
          .strokeBorder(
            isSelected && isFocused && controlActiveState == .key
              ? Color(nsColor: .keyboardFocusIndicatorColor) : .clear,
            lineWidth: 2
          )
          .padding(-2)
      )
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

struct OpenToastView: View {
  let toast: Hub.OpenToast

  var body: some View {
    // Inverse surface: the window's text and background colours swapped.
    Label {
      HStack(spacing: 0) {
        Text(toast.lead)
          .fixedSize()
        Text(toast.name)
          .truncationMode(.middle)
        Text(toast.counts)
          .fixedSize()
      }
      .lineLimit(1)
    } icon: {
      Image(systemName: toast.failed.isEmpty ? "arrow.up.forward.app" : "exclamationmark.triangle")
    }
    .font(.bodySm)
    .foregroundStyle(Color(.neutralBg))
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(Color(.neutralText), in: .rect(cornerRadius: 6))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(toast.message))
    // As wide as the floating panel's toast at most: the check for a covered hub corner only
    // looks that far left.
    .frame(maxWidth: FloatingToast.size.width - 48, alignment: .trailing)
    // Keyed on the whole toast, not its text: a second Open of the same workspace keeps this view
    // and its text, and only the toast's id changes. Failures arrive later and change the text.
    .onChange(of: toast, initial: true) {
      AccessibilityNotification.Announcement(toast.message).post()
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
    // A colour background reaches into the safe area by default, which here is under the toolbar.
    .background(Color(.surfaceContainerHigh), ignoresSafeAreaEdges: [])
    .overlay(alignment: .bottom) { Color(.outlineVariant).frame(height: 1) }
  }

  private var message: String {
    switch problem {
    case .unreadable(let aside?):
      "Your workspaces file could not be read, so Slashie started empty. The old file was kept as \(aside.lastPathComponent)."
    case .unreadable(nil):
      "Your workspaces file could not be read or moved aside. Changes you make now will replace it."
    case .saveFailed:
      "Your changes could not be saved. Check that ~/Library/Application Support/Slashie is writable."
    }
  }
}
