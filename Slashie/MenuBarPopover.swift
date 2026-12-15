import SwiftUI

/// The menu bar item's window: every workspace, filtered, each with its Open button.
struct MenuBarPopover: View {
  let hub: Hub

  @State private var query = ""
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings
  @Environment(\.dismiss) private var dismiss

  private var matches: [Workspace] {
    let query = query.trimmingCharacters(in: .whitespaces)
    return hub.store.workspaces.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Image(.menuBarIcon).foregroundStyle(Color(.primary))
        Text(AppInfo.name).font(.titleMd).foregroundStyle(Color(.neutralText))
        Spacer()
        Text("^[\(hub.store.workspaces.count) workspace](inflect: true)")
          .font(.monoSm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .background(Color(.surfaceContainerLow))
      divider

      TextField("Jump to Workspace…", text: $query)
        .textFieldStyle(.roundedBorder)
        .padding(12)
      divider

      ScrollView {
        VStack(spacing: 0) {
          if matches.isEmpty {
            Text(
              verbatim: hub.store.workspaces.isEmpty
                ? "No workspaces yet. Create one in the Slashie window."
                : "No workspaces match “\(query)”."
            )
            .font(.bodySm)
            .foregroundStyle(Color(.onSurfaceVariant))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
          }
          ForEach(matches) { workspace in
            if workspace.id != matches.first?.id { divider }
            row(workspace)
          }
        }
      }
      .frame(maxHeight: 420)
      .fixedSize(horizontal: false, vertical: true)
      divider

      HStack {
        Button("Open Slashie Window", systemImage: "macwindow") {
          openWindow(id: "hub")
          NSApp.activate()
          dismiss()
        }
        .buttonStyle(.plain)
        .font(.labelLg)
        .foregroundStyle(Color(.primary))
        Spacer()
        Button("Settings", systemImage: "gearshape") {
          openSettings()
          NSApp.activate()
          dismiss()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(IconButtonStyle())
        .help("Settings")
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 8)
      .background(Color(.surfaceContainerLow))
    }
    .frame(width: 384)
    .background(Color(.neutralBg))
    .onAppear { hub.reached.insert(.menuBarPopover) }
  }

  private var divider: some View {
    Color(.outlineVariant).frame(height: 1)
  }

  private func row(_ workspace: Workspace) -> some View {
    let canOpen = workspace.items.contains(where: \.isEnabled)
    return HStack(spacing: 12) {
      Image(systemName: workspace.icon)
        .font(.system(size: 16))
        .foregroundStyle(Color(.onSecondaryContainer))
        .frame(width: 36, height: 36)
        .background(Color(.secondaryContainer), in: .rect(cornerRadius: 4))
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 6) {
          Text(workspace.name).font(.titleMd).foregroundStyle(Color(.neutralText))
            .lineLimit(1)
          if hub.activeWorkspace == workspace.id {
            HStack(spacing: 4) {
              Circle().fill(Color(.success)).frame(width: 8, height: 8)
              Text("Active").font(.labelSm).foregroundStyle(Color(.onSurfaceVariant))
            }
          }
        }
        Self.summary(workspace)
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
          .lineLimit(1)
      }
      Spacer(minLength: 0)
      if let hotkey = workspace.hotkey {
        Text(hotkey.description).font(.monoSm).foregroundStyle(Color(.onSurfaceVariant))
      }
      Button("Open") {
        hub.open(workspace)
        dismiss()
      }
      .disabled(!canOpen)
      .help(canOpen ? "Open this workspace’s apps and tabs" : "Turn on an app or tab to open")
      .accessibilityLabel(Text(verbatim: "Open \(workspace.name)"))
    }
    .padding(12)
  }

  /// "<browser> · <n> apps · <n> tabs", the browser left out with no browser profile.
  static func summary(_ workspace: Workspace) -> Text {
    let browser =
      switch workspace.browserProfile {
      case .chromium(let browser, _): "\(browser.rawValue) · "
      case .safari: "Safari · "
      case nil: ""
      }
    return Text(
      "\(browser)^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
    )
  }
}

/// The menu bar item: the icon, and the active workspace's name when Settings asks for it.
struct MenuBarLabel: View {
  let hub: Hub
  let settings: AppSettings

  var body: some View {
    Image(.menuBarIcon)
    // Looked up by id on each render, so a rename shows and a deleted workspace leaves the icon.
    if settings.showsActiveWorkspaceInMenuBar,
      let name = hub.store.workspaces.first(where: { $0.id == hub.activeWorkspace })?.name
    {
      Text(Self.title(name))
    }
  }

  static func title(_ name: String) -> String {
    name.count <= 20 ? name : "\(name.prefix(10))…\(name.suffix(9))"
  }
}
