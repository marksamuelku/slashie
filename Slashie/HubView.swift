import SwiftUI

struct HubView: View {
  @Bindable var hub: Hub

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hasRoomForLabels = true

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: hub.isEditing)
      .safeAreaInset(edge: .top, spacing: 0) {
        if let problem = hub.store.problem {
          ProblemBanner(problem: problem) { hub.store.problem = nil }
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
      .modifier(EditorSheets(hub: hub))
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
      .frame(minWidth: 760, minHeight: 560)
      .onGeometryChange(for: Bool.self) {
        $0.size.width >= ToolbarLabelStyle.minimumWidth
      } action: {
        hasRoomForLabels = $0
      }
      // Reached only while the name field has focus. Once focus has left a refused name, Esc goes
      // to a group name's own handler or nowhere, so that name is put back from the field itself.
      .onExitCommand(perform: hub.revertName)
      // The window reopens on the grid. Opening on the editor, AppKit would focus the name field
      // with its text selected, where a stray key replaces the name.
      .onDisappear(perform: hub.windowClosed)
      // AppKit focuses the name field when the window opens on the editor (a menu command from a
      // closed window), with its text selected: a stray key would replace the name, and quitting
      // saves it. The window isn't key yet when the app opens in the background, so it's found by
      // the Window scene's id, not as the key window.
      .onAppear {
        NSApp.windows.first { $0.identifier?.rawValue == "hub" }?.makeFirstResponder(nil)
      }
  }

  @ViewBuilder private var content: some View {
    if hub.isEditing, let workspace = hub.selectedWorkspace {
      WorkspaceEditor(workspace: hub.binding(for: workspace), hub: hub)
        .id(workspace.id)
        .navigationTitle(Text(verbatim: workspace.name))
        .navigationSubtitle(Text(verbatim: WorkspaceEditor.subtitle(workspace)))
        .toolbar {
          ToolbarItem(placement: .navigation) {
            Button("All Workspaces", systemImage: "chevron.left", action: hub.showAllWorkspaces)
              .help("All Workspaces")
          }
          ToolbarItemGroup(placement: .primaryAction) {
            Button("Duplicate", systemImage: "plus.square.on.square") { hub.duplicate(workspace) }
              .help("Duplicate")
            Menu("More", systemImage: "ellipsis.circle") {
              // With the Dock icon off there is no Workspace menu, and with one group no button in
              // the header.
              Button("New Launch Group", action: hub.addGroup)
              Divider()
              Button("Delete Workspace…") { hub.requestDeletion(of: workspace) }
            }
            .menuIndicator(.hidden)
            .help("More")
            // ⌘O is the Workspace menu's Open Workspace, which acts on the edited workspace.
            Button("Open Workspace", systemImage: "play.fill") { hub.open(workspace) }
              .labelStyle(.titleAndIcon)
              .buttonStyle(.borderedProminent)
              .buttonBorderShape(.capsule)
              .disabled(!workspace.items.contains(where: \.isEnabled))
              .help(
                workspace.items.contains(where: \.isEnabled)
                  ? "Open this workspace’s apps and tabs (⌘O)" : "Turn on an app or tab to open")
          }
        }
        // SwiftUI keeps the last pointer until it meets another style: opened with ⌘E, the editor
        // would keep the hand of the tile that was under the pointer.
        .pointerStyle(.default)
        .transition(.push(from: .trailing))
    } else {
      Group {
        if hub.store.workspaces.isEmpty {
          EmptyWorkspaceGrid(hub: hub)
        } else {
          WorkspaceGrid(hub: hub)
        }
      }
      .navigationTitle("Workspaces")
      .navigationSubtitle(
        hub.store.workspaces.isEmpty
          ? Text("No workspaces yet")
          : Text("^[\(hub.store.workspaces.count) workspace](inflect: true)")
      )
      .toolbar {
        // The system's glass capsule would wrap the field's own fill in a second shape.
        if #available(macOS 26, *) {
          ToolbarItem(placement: .principal) { searchField }
            .sharedBackgroundVisibility(.hidden)
        } else {
          ToolbarItem(placement: .principal) { searchField }
        }
        ToolbarItemGroup(placement: .primaryAction) {
          Group {
            Button("Capture Current Session", systemImage: "camera.viewfinder") {
              hub.requestCapture(saveTo: hub.selection)
            }
            .help("Capture Current Session (⌥⌘N)")
            Button("New Workspace", systemImage: "plus") { hub.requestNewWorkspace() }
              .help("New Workspace (⌘N)")
          }
          .labelStyle(ToolbarLabelStyle(showsTitle: hasRoomForLabels))
          .pointerStyle(.link)
          .trackHover(.constant(false), setsHand: true)
          // New buttons, not restyled ones: a toolbar item that dropped its name keeps its narrow
          // width when the name comes back.
          .id(hasRoomForLabels)
        }
      }
      .transition(.push(from: .leading))
    }
  }

  /// Not a text field: the grid has no filter, and search is the quick switcher's.
  private var searchField: some View {
    Button(action: hub.toggleQuickSwitcher) {
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass")
        // A Spacer here drops the whole toolbar item.
        Text("Search")
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(verbatim: "⌘K")
      }
      .foregroundStyle(.secondaryText)
      .padding(.horizontal, 8)
      .frame(width: 300, height: 28)
      .background(.quaternary, in: .rect(cornerRadius: 8))
    }
    .buttonStyle(HoverFillButtonStyle(cornerRadius: 8, isInToolbar: true))
  }
}

/// The grid's toolbar buttons: symbol and name where the window has room, else the symbol alone.
private struct ToolbarLabelStyle: LabelStyle {
  /// The window's width from which both names fit beside the centred search field. Narrower, the
  /// toolbar would push the buttons into its overflow menu instead of dropping their names.
  nonisolated static let minimumWidth: CGFloat = 1080

  let showsTitle: Bool

  func makeBody(configuration: Configuration) -> some View {
    if showsTitle {
      Label(configuration).labelStyle(.titleAndIcon)
    } else {
      Label(configuration).labelStyle(.iconOnly)
    }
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
      Image(
        systemName: toast.failed.isEmpty && !toast.isUnknownName
          ? "arrow.up.forward.app" : "exclamationmark.triangle")
    }
    .font(.callout)
    .foregroundStyle(Color(nsColor: .windowBackgroundColor))
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .background(Color(nsColor: .textColor), in: .rect(cornerRadius: 6))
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
        .foregroundStyle(.orange)
      Text(message)
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
      if case .unreadable(let aside?) = problem {
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([aside]) }
      }
      Button(action: dismiss) {
        Label("Dismiss", systemImage: "xmark")
          .labelStyle(.iconOnly)
          .frame(width: 32, height: 32)
          .contentShape(.rect)
      }
      .buttonStyle(.borderless)
      .help("Dismiss")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    // A colour background reaches into the safe area by default, which here is under the toolbar.
    .background(.bar, ignoresSafeAreaEdges: [])
    .overlay(alignment: .bottom) { Divider() }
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
