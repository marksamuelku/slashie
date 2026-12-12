import SwiftUI

/// The inspector's card for saving and forgetting where a workspace's app windows go.
struct WindowLayoutCard: View {
  let workspace: Workspace
  let hub: Hub

  var body: some View {
    let saved = workspace.apps.count { $0.app.frame != nil }
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Window Layout").font(.titleMd).foregroundStyle(Color(.neutralText))
        Text("Places each app’s front window where it was saved.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }
      if hub.isAccessibilityGranted {
        Group {
          if let layoutSave = hub.layoutSave, layoutSave.workspace == workspace.id {
            Text(
              Self.savedMessage(
                saved: layoutSave.saved, skipped: layoutSave.skipped,
                notRunning: layoutSave.notRunning))
          } else {
            Text(Self.status(saved: saved, apps: workspace.apps.count))
          }
        }
        .font(.monoSm)
        .foregroundStyle(Color(.onSurfaceVariant))
      } else {
        VStack(alignment: .leading, spacing: 8) {
          Label(
            "Window layout and hiding need Accessibility. Apps and tabs still open without it.",
            systemImage: "exclamationmark.triangle"
          )
          .font(.bodySm)
          .foregroundStyle(Color(.warning))
          Button("Open System Settings") { PermissionHelper.open(.accessibility) }
        }
      }
      // Stacked: side by side the two need more than the 288 pt inspector's card has.
      VStack(alignment: .leading, spacing: 8) {
        Button("Save Window Layout") { hub.saveWindowLayout(of: workspace) }
          .disabled(!hub.isAccessibilityGranted || hub.savingLayouts.contains(workspace.id))
          .help(hub.isAccessibilityGranted ? "" : "Needs Accessibility")
        if saved > 0 {
          Button("Forget Layout") { hub.requestLayoutForget(of: workspace) }
        }
      }
    }
    .buttonStyle(SecondaryButtonStyle())
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
  }

  static func status(saved: Int, apps: Int) -> String {
    saved == 0
      ? "No saved positions yet"
      : "\(saved) of \(apps) \(apps == 1 ? "app" : "apps") \(saved == 1 ? "has" : "have") a saved position"
  }

  static func savedMessage(saved: Int, skipped: [Hub.SkippedApp], notRunning: Int) -> String {
    var message = "Saved \(saved) \(saved == 1 ? "app" : "apps")."
    switch notRunning {
    case 0: break
    case 1: message += " 1 wasn’t running."
    default: message += " \(notRunning) weren’t running."
    }
    guard !skipped.isEmpty else { return message }
    let names = skipped.map { app in
      switch app.reason {
      case .fullScreen: "\(app.name) (full screen)"
      case .minimized: "\(app.name) (minimized)"
      }
    }
    return "\(message) Skipped \(names.joined(separator: ", "))."
  }
}
