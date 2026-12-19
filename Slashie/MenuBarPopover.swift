import SwiftUI

/// The menu bar item's window: every workspace as a tile, filtered; a click opens it.
struct MenuBarPopover: View {
  let hub: Hub
  let dismiss: () -> Void

  @State private var query = ""
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  private var matches: [Workspace] {
    let query = query.trimmingCharacters(in: .whitespaces)
    return hub.store.workspaces.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
  }

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Jump to Workspace…", text: $query).textFieldStyle(.plain)
      }
      .padding(.horizontal, 8)
      .frame(height: 28)
      .background(.quaternary, in: .rect(cornerRadius: 7))

      ScrollView {
        if matches.isEmpty {
          Text(
            verbatim: hub.store.workspaces.isEmpty
              ? "No workspaces yet. Create one in the Slashie window."
              : "No workspaces match “\(query)”."
          )
          .font(.callout)
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 8)
        }
        LazyVGrid(columns: Array(repeating: GridItem(spacing: 10), count: 2), spacing: 10) {
          ForEach(matches) { workspace in
            WorkspaceTile(workspace: workspace, isActive: hub.activeWorkspace == workspace.id) {
              hub.open(workspace)
              dismiss()
            }
            // Outside the tile, whose button is disabled with nothing on: it can still be edited.
            .contextMenu {
              Button("Open Workspace") {
                hub.open(workspace)
                dismiss()
              }
              .disabled(!workspace.items.contains(where: \.isEnabled))
              Button("Edit Workspace") {
                openWindow(id: "hub")
                NSApp.bringForward()
                // Behind a sheet, the editor would change under it: the sheet acts on the
                // selected workspace.
                if !hub.isPresenting { hub.edit(workspace.id) }
                dismiss()
              }
            }
          }
        }
      }
      .frame(maxHeight: 420)
      .fixedSize(horizontal: false, vertical: true)
      // With "Show scroll bars: Always", a visible scroller takes its width from the grid, which
      // then no longer lines up with the field and the footer.
      .scrollIndicators(.never)

      Divider()
      HStack(spacing: 4) {
        Button {
          openWindow(id: "hub")
          NSApp.bringForward()
          hub.requestCapture(saveTo: nil)
          dismiss()
        } label: {
          Label("Capture Current Session…", systemImage: "camera.viewfinder")
            .foregroundStyle(Color.primary)
            .frame(height: 20)
        }
        Spacer()
        Button {
          openWindow(id: "hub")
          NSApp.bringForward()
          dismiss()
        } label: {
          Label("Open Slashie Window", systemImage: "macwindow")
            .labelStyle(.iconOnly)
            .frame(height: 20)
        }
        .help("Open Slashie Window")
        Button {
          openSettings()
          NSApp.bringForward()
          dismiss()
        } label: {
          Label("Settings", systemImage: "gearshape")
            .labelStyle(.iconOnly)
            .frame(height: 20)
        }
        .help("Settings")
      }
      .buttonStyle(.accessoryBar)
    }
    .padding(12)
    .frame(width: 400)
    .onAppear { hub.reached.insert(.menuBarPopover) }
  }
}

private struct WorkspaceTile: View {
  let workspace: Workspace
  let isActive: Bool
  let open: () -> Void

  @State private var isHovered = false

  var body: some View {
    let canOpen = workspace.items.contains(where: \.isEnabled)
    let line =
      isActive
      ? Text("Active")
      : Text(
        "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
      )
    Button(action: open) {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top) {
          // Beside a long hotkey, the icons give way rather than the key.
          ViewThatFits(in: .horizontal) {
            icons(upTo: 4)
            icons(upTo: 3)
            icons(upTo: 2)
          }
          Spacer(minLength: 0)
          if let hotkey = workspace.hotkey {
            Text(hotkey.description).font(.subheadline).foregroundStyle(.secondary).fixedSize()
          }
        }
        Spacer(minLength: 0)
        Text(workspace.name).font(.headline).lineLimit(1)
        HStack(spacing: 4) {
          line.foregroundStyle(.secondary)
          Spacer(minLength: 0)
          Text("\(Image(systemName: "play.fill")) Open")
            .fixedSize()
            .opacity(isHovered && canOpen ? 1 : 0)
        }
        .font(.subheadline)
        .lineLimit(1)
      }
      .padding(12)
      .frame(maxWidth: .infinity, minHeight: 118, maxHeight: 118, alignment: .leading)
    }
    .buttonStyle(WorkspaceTileStyle(isActive: isActive, canOpen: canOpen, isHovered: isHovered))
    .disabled(!canOpen)
    .opacity(canOpen ? 1 : 0.25)
    .onHover { isHovered = $0 }
    .help(canOpen ? "Open this workspace’s apps and tabs" : "Turn on an app or tab to open")
    .accessibilityLabel(Text(verbatim: "Open \(workspace.name)"))
    .accessibilityValue(
      workspace.hotkey.map { line + Text(verbatim: ", \($0.description)") } ?? line)
  }

  private func icons(upTo count: Int) -> some View {
    HStack(spacing: -4) {
      ForEach(workspace.apps.prefix(count), id: \.item.id) { AppIcon(url: $0.app.url, size: 24) }
      if workspace.apps.count > count {
        Text(verbatim: "+\(workspace.apps.count - count)")
          .font(.callout)
          .foregroundStyle(.secondary)
          .padding(.leading, 10)
      }
    }
    .fixedSize()
  }
}

struct WorkspaceTileStyle: ButtonStyle {
  let isActive: Bool
  let canOpen: Bool
  let isHovered: Bool

  func makeBody(configuration: Configuration) -> some View {
    let shape = RoundedRectangle(cornerRadius: 14)
    configuration.label
      .background {
        shape.fill(Color(isActive ? .cardSelected : .card))
        if let highlight = Self.highlight(
          canOpen: canOpen, isHovered: isHovered, isPressed: configuration.isPressed)
        {
          shape.fill(Color(nsColor: highlight))
        }
      }
      .overlay {
        shape.strokeBorder(
          isActive ? Color.accentColor : Color(.cardBorder), lineWidth: isActive ? 2.5 : 1)
      }
      .contentShape(shape)
  }

  /// Drawn over the resting fill, so the active tile, whose resting fill is stronger, reacts too.
  static func highlight(canOpen: Bool, isHovered: Bool, isPressed: Bool) -> NSColor? {
    guard canOpen else { return nil }
    if isPressed { return .systemFill }
    return isHovered ? .tertiarySystemFill : nil
  }
}

/// The text beside the menu bar item's icon.
enum MenuBarLabel {
  /// The active workspace's name when Settings asks for it, else empty.
  @MainActor static func title(hub: Hub) -> String {
    // Looked up by id on each read, so a rename shows and a deleted workspace leaves the icon.
    guard hub.settings.showsActiveWorkspaceInMenuBar,
      let name = hub.store.workspaces.first(where: { $0.id == hub.activeWorkspace })?.name
    else { return "" }
    return title(name)
  }

  static func title(_ name: String) -> String {
    name.count <= 20 ? name : "\(name.prefix(10))…\(name.suffix(9))"
  }
}
