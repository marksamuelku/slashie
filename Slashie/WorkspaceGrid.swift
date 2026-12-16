import SwiftUI

/// The hub's grid of workspace tiles: a click selects a tile, Open launches it, and Edit or a
/// double-click opens its editor.
struct WorkspaceGrid: View {
  let hub: Hub

  @FocusState private var isFocused: Bool
  /// The grid's column count, which ↑ and ↓ step by.
  @State private var columns = 1
  /// Read once for every tile's summary, and again when Slashie becomes active, as the Browser
  /// Profile card does.
  @State private var browsers = ChromiumBrowser.detectInstalled()

  private static let minimumColumnWidth: CGFloat = 320
  private static let gap: CGFloat = 18
  private static let inset: CGFloat = 24

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVGrid(
          columns: [GridItem(.adaptive(minimum: Self.minimumColumnWidth), spacing: Self.gap)],
          spacing: Self.gap
        ) {
          ForEach(hub.store.workspaces) { workspace in
            WorkspaceTile(
              workspace: workspace, summary: Self.summary(workspace, browsers: browsers),
              isSelected: hub.selection == workspace.id,
              isActive: hub.activeWorkspace == workspace.id, hub: hub
            ) {
              hub.select(workspace.id)
              isFocused = true
            }
            .id(workspace.id)
          }
        }
        .padding(Self.inset)
        // On the grid, not the scroll view: a legacy scroll bar takes its width from the columns.
        .onGeometryChange(for: Int.self) {
          Self.columns(fitting: $0.size.width)
        } action: {
          columns = $0
        }
      }
      // Taps a tile doesn't take land here: the empty grid clears the selection.
      .contentShape(.rect)
      .onTapGesture {
        hub.selection = nil
        isFocused = true
      }
      .focusable()
      .focusEffectDisabled()
      .focused($isFocused)
      .onAppear { isFocused = true }
      .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
        let offset =
          switch press.key {
          case .leftArrow: -1
          case .rightArrow: 1
          case .upArrow: -columns
          default: columns
          }
        hub.moveSelection(by: offset)
        return .handled
      }
      .onKeyPress(.return) {
        guard let workspace = hub.selectedWorkspace else { return .ignored }
        // Open is disabled for these; the key has no button to grey out.
        guard workspace.items.contains(where: \.isEnabled) else {
          NSSound.beep()
          return .handled
        }
        hub.open(workspace)
        return .handled
      }
      // A duplicate or a new workspace is selected at the end, maybe out of view.
      // Initial too: back from the editor, or reopened, the grid starts at the top, maybe with the
      // selected tile below the window's edge.
      .onChange(of: hub.selection, initial: true) {
        if let id = hub.selection { proxy.scrollTo(id) }
      }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  /// The columns an adaptive grid of `width` lays out, as `LazyVGrid` does: each at least the
  /// minimum wide, the gap between them, inside the inset.
  nonisolated static func columns(fitting width: CGFloat) -> Int {
    max(1, Int((width - 2 * inset + gap) / (minimumColumnWidth + gap)))
  }

  /// "<n> apps · <n> tabs", then the browser and profile ("Google Chrome · Client A", "Safari") or
  /// "No browser profile". A profile not among `browsers` shows its directory, as the Browser
  /// Profile picker does.
  nonisolated static func summary(_ workspace: Workspace, browsers: [DetectedBrowser]) -> String {
    let counts = String(
      AttributedString(
        localized:
          "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
      ).characters)
    // Names go in after the localized part: interpolated into it, they are read as Markdown.
    switch workspace.browserProfile {
    case .chromium(let browser, let directory):
      let profiles = browsers.first { $0.browser == browser }.flatMap { try? $0.profiles.get() }
      let name = profiles?.first { $0.directory == directory }?.name ?? directory
      // Short: the summary is one line, and it ends with the profile name.
      let browserName =
        switch browser {
        case .chrome: "Chrome"
        case .brave: "Brave"
        case .edge: "Edge"
        }
      return "\(counts) · \(browserName) · \(name)"
    case .safari:
      return "\(counts) · Safari"
    case nil:
      return "\(counts) · \(String(localized: "No browser profile"))"
    }
  }
}

private struct WorkspaceTile: View {
  let workspace: Workspace
  let summary: String
  let isSelected: Bool
  let isActive: Bool
  let hub: Hub
  let select: () -> Void

  private var canOpen: Bool { workspace.items.contains(where: \.isEnabled) }

  var body: some View {
    card
      .contentShape(.rect(cornerRadius: 16))
      // One gesture read by click count, not a count-2 gesture beside this one: that would delay
      // the first click's selection, or, made simultaneous, fire on a double-click on Open too.
      .onTapGesture {
        if NSApp.currentEvent?.clickCount == 2 {
          hub.edit(workspace.id)
        } else {
          select()
        }
      }
      .contextMenu {
        Button("Open Workspace") { hub.open(workspace) }
          .disabled(!canOpen)
        Button("Edit Workspace") { hub.edit(workspace.id) }
        Divider()
        Button("Duplicate") { hub.duplicate(workspace) }
        Button("Delete…", role: .destructive) { hub.requestDeletion(of: workspace) }
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel(Text(verbatim: workspace.name))
      .accessibilityAddTraits(isSelected ? .isSelected : [])
      // The tap gesture is no accessibility action: VoiceOver and other clients select with this.
      .accessibilityAction { select() }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: 0) {
      status
      Spacer(minLength: 12)
      Text(workspace.name)
        .font(.tileTitle)
        .lineLimit(1)
      Text(summary)
        .font(.callout)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.top, 2)
      actions
        .padding(.top, 14)
    }
    .padding(20)
    .frame(height: 292)
    .background {
      RoundedRectangle(cornerRadius: 16)
        .fill(Color(isSelected ? .cardSelected : .card))
        // The 1 pt shadow DESIGN.md gives cards in light; dark's window swallows it.
        .shadow(color: .black.opacity(0.08), radius: 0.5, y: 1)
    }
    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(.cardBorder)))
    .overlay {
      if isSelected {
        RoundedRectangle(cornerRadius: 16).strokeBorder(Color.accentColor, lineWidth: 2.5)
      }
    }
  }

  private var status: some View {
    HStack(spacing: 6) {
      Image(systemName: workspace.icon)
        .font(.system(size: 22))
        .foregroundStyle(.tint)
        .accessibilityHidden(true)
      Spacer()
      if isActive {
        Circle().fill(.green).frame(width: 7, height: 7)
        Text("Active")
      }
      if let hotkey = workspace.hotkey {
        Text(hotkey.description).padding(.leading, 6)
      }
    }
    .font(.callout)
    .foregroundStyle(.secondary)
  }

  private var actions: some View {
    HStack(spacing: 8) {
      appIcons
      if isSelected {
        Button("Edit") { hub.edit(workspace.id) }
          .buttonStyle(.bordered)
      }
      openButton
    }
    .buttonBorderShape(.capsule)
    .controlSize(.large)
    // As tall as the app icons, so a tile with no apps lines its name up with the others.
    .frame(minHeight: 36)
  }

  /// At most 5 icons, then "+<n>". Where the tile has no room for them beside Edit and Open, the
  /// icons overlap more, and only then do fewer show, so the count is never cut. Overlapped, 5
  /// icons fit the narrowest tile: a "+1" never takes the place of one icon.
  private var appIcons: some View {
    ViewThatFits(in: .horizontal) {
      appIcons(showing: 5, overlap: 6)
      appIcons(showing: 5, overlap: 16)
      appIcons(showing: 4, overlap: 16)
      appIcons(showing: 3, overlap: 16)
      appIcons(showing: 2, overlap: 16)
      appIcons(showing: 1, overlap: 16)
    }
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    // Past even one icon and its count, Edit and Open keep their width.
    .clipped()
  }

  private func appIcons(showing limit: Int, overlap: CGFloat) -> some View {
    let apps = workspace.apps
    let shown = min(limit, apps.count)
    return HStack(spacing: -overlap) {
      ForEach(apps.prefix(shown), id: \.item.id) { _, app in
        AppIcon(url: app.url, size: 36)
      }
      if apps.count > shown {
        Text("+\(apps.count - shown)")
          .font(.callout)
          .foregroundStyle(.secondary)
          .padding(.leading, overlap + 6)
      }
    }
    .fixedSize()
  }

  @ViewBuilder private var openButton: some View {
    let button = Button("Open", systemImage: "play.fill") { hub.open(workspace) }
      .disabled(!canOpen)
      .help(canOpen ? "Open this workspace’s apps and tabs" : "Turn on an app or tab to open")
      .accessibilityLabel(Text(verbatim: "Open \(workspace.name)"))
    if isSelected {
      button.buttonStyle(.borderedProminent)
    } else {
      button.buttonStyle(.bordered)
    }
  }
}
