import SwiftUI

@main
struct SlashieApp: App {
  @State private var hub = Hub(store: WorkspaceStore())

  var body: some Scene {
    Window(AppInfo.name, id: "hub") {
      HubView(hub: hub)
        // Quitting doesn't take focus from the name field, so a typed name would be lost.
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
        ) {
          _ in hub.commitName()
        }
    }
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Workspace") { hub.isCreatingWorkspace = true }
          .keyboardShortcut("n")
          .disabled(hub.isPresenting)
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
        // No ⌘⌫: it would take the shortcut away from text fields, where it deletes a line.
        Button("Delete Workspace…") {
          if let workspace = hub.selectedWorkspace { hub.requestDeletion(of: workspace) }
        }
        .disabled(!hub.canEditSelection)
      }
    }
    Settings {
      SettingsView(hub: hub)
    }
    MenuBarExtra {
      MenuBarPopover(hub: hub)
    } label: {
      Image(systemName: AppInfo.menuBarSymbol)
    }
    .menuBarExtraStyle(.window)
  }
}

enum AppInfo {
  static let name = "Slashie"
  // A placeholder until the app's own menu bar glyph is in the asset catalog.
  static let menuBarSymbol = "square.stack.3d.up"
}
