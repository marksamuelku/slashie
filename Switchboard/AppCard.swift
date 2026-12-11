import SwiftUI

/// One app item in the workspace editor's grid. A disabled app keeps its card, dimmed.
struct AppCard: View {
  let app: AppItem
  @Binding var isEnabled: Bool
  let edit: () -> Void
  let remove: () -> Void

  @State private var isHovered = false

  var body: some View {
    HStack(spacing: 12) {
      Button(action: edit) {
        HStack(spacing: 12) {
          AppIcon(url: app.url, size: 32)
          VStack(alignment: .leading, spacing: 2) {
            Text(app.name).font(.titleMd).foregroundStyle(Color(.neutralText))
            Text(detail).font(.bodySm).foregroundStyle(Color(.onSurfaceVariant))
          }
          .lineLimit(1)
          Spacer(minLength: 0)
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .help("Edit what \(app.name) opens")
      .opacity(isEnabled ? 1 : 0.5)

      Toggle("Open \(app.name)", isOn: $isEnabled)
        .toggleStyle(.checkbox)
        .tint(Color(.primary))
        .labelsHidden()
        .help(isEnabled ? "Opens with the workspace" : "Skipped when the workspace opens")
      Button("Remove \(app.name)", systemImage: "trash", action: remove)
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .help("Remove")
    }
    .padding(12)
    .background(
      Color(isHovered ? .surfaceContainer : .surfaceContainerLowest), in: .rect(cornerRadius: 8)
    )
    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
    .onHover { isHovered = $0 }
  }

  private var detail: String {
    if !app.opens.isEmpty { return app.opens.map(\.displayName).joined(separator: ", ") }
    return app.note.isEmpty ? "Opens on its own" : app.note
  }
}

struct AppIcon: View {
  let url: URL
  let size: CGFloat

  var body: some View {
    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
      .resizable()
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

extension URL {
  /// A file's name, or a web URL without its scheme.
  var displayName: String {
    isFileURL ? lastPathComponent : absoluteString.replacing(/^https?:\/\//, with: "")
  }
}

extension AppItem {
  /// Asks for apps with an open panel on /Applications; empty when cancelled.
  @MainActor static func chooseFromApplications() -> [AppItem] {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(filePath: "/Applications")
    panel.allowedContentTypes = [.application]
    panel.allowsMultipleSelection = true
    panel.prompt = "Add"
    guard panel.runModal() == .OK else { return [] }
    return panel.urls.map { AppItem(url: $0, name: $0.deletingPathExtension().lastPathComponent) }
  }
}
