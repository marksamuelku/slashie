import SwiftUI

/// The editor's card for saving and forgetting where a workspace's app windows go.
struct WindowLayoutCard: View {
  let workspace: Workspace
  let hub: Hub
  var focusedSetting: FocusState<WorkspaceSetting?>.Binding

  nonisolated static let accessibilityMessage =
    "Window layout and hiding need Accessibility. Apps and tabs still open without it."

  var body: some View {
    let saved = workspace.apps.count { $0.app.frame != nil }
    EditorCard(title: "Window Layout", symbol: "rectangle.split.2x1") {
      // Side by side where the card is wide enough, else stacked.
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) { buttons(saved: saved) }
        VStack(alignment: .leading, spacing: 8) { buttons(saved: saved) }
      }
      .buttonStyle(.bordered)
      Group {
        if let layoutSave = hub.layoutSave, layoutSave.workspace == workspace.id {
          Text(Self.savedMessage(layoutSave))
        } else {
          Text(Self.status(saved: saved, apps: workspace.apps.count))
        }
      }
      .font(.subheadline)
      .foregroundStyle(.secondaryText)
      if !hub.isAccessibilityGranted {
        Label(Self.accessibilityMessage, systemImage: "exclamationmark.triangle")
          .font(.callout)
          .labelStyle(.warning)
        Button("Open System Settings") { PermissionHelper.open(.accessibility) }
          .buttonStyle(.bordered)
          .focused(focusedSetting, equals: .windowLayout)
      }
    }
  }

  @ViewBuilder private func buttons(saved: Int) -> some View {
    Button("Save Window Layout") { hub.saveWindowLayout(of: workspace) }
      .disabled(!hub.isAccessibilityGranted || hub.savingLayouts.contains(workspace.id))
      .help(hub.isAccessibilityGranted ? "" : "Needs Accessibility")
    Button("Forget Layout") { hub.requestLayoutForget(of: workspace) }
      .disabled(saved == 0)
  }

  static func status(saved: Int, apps: Int) -> String {
    saved == 0
      ? "Places each app’s front window where it was saved."
      : "\(saved) of \(apps) \(apps == 1 ? "app" : "apps") \(saved == 1 ? "has" : "have") a saved position"
  }

  static func savedMessage(_ save: Hub.LayoutSave) -> String {
    var message = "Saved \(save.saved) \(save.saved == 1 ? "app" : "apps")."
    switch save.notRunning {
    case 0: break
    case 1: message += " 1 wasn’t running."
    default: message += " \(save.notRunning) weren’t running."
    }
    guard !save.skipped.isEmpty else { return message }
    let names = save.skipped.map { app in
      switch app.reason {
      case .fullScreen: "\(app.name) (full screen)"
      case .minimized: "\(app.name) (minimized)"
      }
    }
    return "\(message) Skipped \(names.joined(separator: ", "))."
  }
}
