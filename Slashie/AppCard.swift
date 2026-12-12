import SwiftUI

/// One app item in the workspace editor's grid. A disabled app keeps its card, dimmed.
struct AppCard: View {
  let app: AppItem
  @Binding var isEnabled: Bool
  let problem: String?
  let edit: () -> Void
  let remove: () -> Void

  @State private var isHovered = false

  var body: some View {
    // The reason sits under the row, across the card: the text column beside the icon is too
    // narrow to show a path.
    VStack(alignment: .leading, spacing: 8) {
      row
      if let problem { OpenProblem(message: problem) }
    }
    .padding(12)
    .background(
      Color(isHovered ? .surfaceContainer : .surfaceContainerLowest), in: .rect(cornerRadius: 8)
    )
    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
    .onHover { isHovered = $0 }
  }

  private var row: some View {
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
        .buttonStyle(IconButtonStyle())
        .help("Remove")
    }
  }

  private var detail: String {
    if !app.opens.isEmpty { return app.opens.map(\.displayName).joined(separator: ", ") }
    let note = app.note.trimmingCharacters(in: .whitespacesAndNewlines)
    return note.isEmpty ? "Opens on its own" : note
  }
}

/// Why an item didn't open when its workspace last did.
struct OpenProblem: View {
  let message: String

  var body: some View {
    Label(message, systemImage: "exclamationmark.triangle")
      .font(.bodySm)
      .foregroundStyle(Color(.error))
      // A tab row clips its lines to one; the reason shows whole.
      .lineLimit(nil)
      .fixedSize(horizontal: false, vertical: true)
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
  /// A web URL as a person reads it: the host and path in Unicode, not punycode and %-escapes.
  var displayAddress: String {
    let address = formatted(.url.port(.always).query(.always).fragment(.always))
    // The formatter drops a path's last "/" when nothing follows it, but only an empty path is
    // the same page with or without it: "example.com/board/" is not "example.com/board".
    guard path() != "/", path().hasSuffix("/"), query() == nil, fragment() == nil else {
      return address
    }
    return address + "/"
  }

  /// A file's name, or a web URL's display address. Only `https://` is dropped, so an http
  /// address never reads the same as its https twin; `http://` shows in lowercase however it was
  /// typed.
  var displayName: String {
    isFileURL
      ? lastPathComponent
      : displayAddress.replacing(/^https?:\/\//.ignoresCase()) {
        $0.output.lowercased() == "https://" ? "" : "http://"
      }
  }
}

extension AppItem {
  /// Asks for apps with an open panel on /Applications, leaving out those in `existing`; empty
  /// when cancelled.
  @MainActor static func chooseFromApplications(excluding existing: [AppItem]) -> [AppItem] {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(filePath: "/Applications")
    panel.allowedContentTypes = [.application]
    panel.allowsMultipleSelection = true
    panel.prompt = "Add"
    guard panel.runModal() == .OK else { return [] }
    return panel.urls.filter { url in !existing.contains { $0.url == url } }.map { url in
      // The localized name ("Zoom" for zoom.us.app); it carries ".app" when Finder shows
      // extensions.
      let name = FileManager.default.displayName(atPath: url.path)
      return AppItem(url: url, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name)
    }
  }
}
