import SwiftUI

@main
struct SlashieApp: App {
  @State private var hub: Hub
  @FocusedValue(\.isHubWindow) private var isHubWindow

  init() {
    let store = WorkspaceStore()
    _hub = State(
      initialValue: Hub(store: store, settings: AppSettings(workspaces: store.workspaces)))
  }

  var body: some Scene {
    Window(AppInfo.name, id: "hub") {
      HubView(hub: hub)
        // Quitting doesn't take focus from the name field, so a typed name would be lost.
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
        ) {
          _ in hub.commitName()
        }
        .focusedSceneValue(\.isHubWindow, true)
    }
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Workspace") { hub.requestNewWorkspace() }
          .keyboardShortcut("n")
          .disabled(hub.isPresenting)
      }
      CommandGroup(after: .windowArrangement) {
        Button("Quick Switcher", action: hub.toggleQuickSwitcher)
          .keyboardShortcut("k")
          .disabled(isHubWindow != true || hub.isPresenting)
      }
      CommandMenu("Workspace") {
        Button("Open Workspace") {
          if let workspace = hub.selectedWorkspace { hub.open(workspace) }
        }
        .keyboardShortcut("o")
        .disabled(
          !hub.canEditSelection
            || hub.selectedWorkspace?.items.contains(where: \.isEnabled) != true)
        Button("Duplicate Workspace") {
          if let workspace = hub.selectedWorkspace { hub.duplicate(workspace) }
        }
        .keyboardShortcut("d")
        .disabled(!hub.canEditSelection)
        Button("Add App…", action: hub.addApps)
          .disabled(!hub.canEditSelection)
        Button("Add Tab…") { hub.isAddingTab = true }
          .disabled(!hub.canEditSelection)
        Button("Save Window Layout") {
          if let workspace = hub.selectedWorkspace { hub.saveWindowLayout(of: workspace) }
        }
        .disabled(!hub.canEditSelection || !hub.isAccessibilityGranted)
        Button("Forget Window Layout…") {
          if let workspace = hub.selectedWorkspace { hub.requestLayoutForget(of: workspace) }
        }
        .disabled(
          !hub.canEditSelection
            || hub.selectedWorkspace?.apps.contains(where: { $0.app.frame != nil }) != true)
        // No ⌘⌫: it would take the shortcut away from text fields, where it deletes a line.
        Button("Delete Workspace…") {
          if let workspace = hub.selectedWorkspace { hub.requestDeletion(of: workspace) }
        }
        .disabled(!hub.canEditSelection)
      }
    }
    Settings {
      SettingsView(hub: hub, settings: hub.settings)
    }
    MenuBarExtra {
      MenuBarPopover(hub: hub)
    } label: {
      MenuBarLabel(hub: hub, settings: hub.settings)
    }
    .menuBarExtraStyle(.window)
  }
}

extension FocusedValues {
  /// Set while the hub window is key: ⌘K opens the quick switcher only from there.
  @Entry var isHubWindow: Bool?
}

enum AppInfo {
  static let name = "Slashie"
}
