import SwiftUI

@main
struct SwitchboardApp: App {
  @State private var hub = Hub(store: WorkspaceStore())

  var body: some Scene {
    Window(AppInfo.name, id: "hub") {
      HubView(hub: hub)
    }
    .commands {
      CommandGroup(replacing: .newItem) {
        Button("New Workspace") { hub.isCreatingWorkspace = true }
          .keyboardShortcut("n")
      }
      CommandMenu("Workspace") {
        Button("Duplicate Workspace") {
          if let workspace = hub.selectedWorkspace { hub.duplicate(workspace) }
        }
        .keyboardShortcut("d")
        .disabled(hub.selection == nil)
        // No ⌘⌫: it would take the shortcut away from text fields, where it deletes a line.
        Button("Delete Workspace…") { hub.pendingDeletion = hub.selectedWorkspace }
          .disabled(hub.selection == nil)
      }
    }
  }
}

enum AppInfo {
  static let name = "Switchboard"
}
