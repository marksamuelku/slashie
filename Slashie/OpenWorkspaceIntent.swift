import AppIntents

/// Open Workspace in the Shortcuts app and, where macOS lists App Shortcuts, Spotlight. It runs in
/// the app, through the one live hub: a second store would rewrite the workspaces file on its own.
struct OpenWorkspaceIntent: AppIntent {
  static let title: LocalizedStringResource = "Open Workspace"
  static let description = IntentDescription(
    "Opens a workspace’s apps and tabs, as its hotkey does.")

  @Parameter(title: "Workspace") var workspace: WorkspaceEntity
  @Dependency private var hub: Hub

  static var parameterSummary: some ParameterSummary { Summary("Open \(\.$workspace)") }

  @MainActor func perform() async throws -> some IntentResult {
    hub.openFromLauncher(workspace.id)
    return .result()
  }
}

struct WorkspaceEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Workspace"
  static let defaultQuery = WorkspaceQuery()

  let id: Workspace.ID
  let name: String

  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WorkspaceQuery: EntityQuery {
  @Dependency private var hub: Hub

  @MainActor func entities(for identifiers: [Workspace.ID]) async throws -> [WorkspaceEntity] {
    hub.store.workspaces.filter { identifiers.contains($0.id) }
      .map { WorkspaceEntity(id: $0.id, name: $0.name) }
  }

  @MainActor func suggestedEntities() async throws -> [WorkspaceEntity] {
    hub.store.workspaces.map { WorkspaceEntity(id: $0.id, name: $0.name) }
  }
}

struct SlashieShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenWorkspaceIntent(), phrases: ["Open \(\.$workspace) in \(.applicationName)"],
      shortTitle: "Open Workspace", systemImageName: "square.grid.2x2")
  }
}
