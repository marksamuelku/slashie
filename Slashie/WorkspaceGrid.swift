import SwiftUI

/// The hub's grid of workspace tiles: a click selects a tile, Open launches it, and Edit or a
/// double-click opens its editor.
struct WorkspaceGrid: View {
  let hub: Hub

  @State private var position: ScrollPosition
  /// Whether the toolbar's inset has reached the scroll view. Before that, scrollTo measures from
  /// the top and loses the offset even when the tile is in view.
  @State private var hasInset = false
  @FocusState private var isFocused: Bool
  /// The grid's column count, which ↑ and ↓ step by.
  @State private var columns = 1
  /// Read once for every tile's summary, and again when Slashie becomes active, as the editor
  /// does.
  @State private var browsers = ChromiumBrowser.detectInstalled()

  private nonisolated static let minimumColumnWidth: CGFloat = 320
  private nonisolated static let gap: CGFloat = 18
  private nonisolated static let inset: CGFloat = 24

  init(hub: Hub) {
    self.hub = hub
    // Not in onAppear: the scroll view reports its first offset before that, over the saved one.
    _position = State(initialValue: ScrollPosition(y: hub.gridOffset))
  }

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
      .scrollPosition($position)
      .onScrollGeometryChange(for: CGFloat.self) {
        $0.contentOffset.y + $0.contentInsets.top
      } action: {
        hub.gridOffset = $1
      }
      .onScrollGeometryChange(for: Bool.self) {
        $0.contentInsets.top > 0
      } action: {
        hasInset = $1
        if hasInset { revealSelection(proxy) }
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
      .onAppear {
        isFocused = true
        // A closed window keeps this view, so on reopening the inset doesn't arrive again.
        if hasInset { revealSelection(proxy) }
      }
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
      .onKeyPress(keys: [.return]) { press in
        // A ↩ that opened a workspace from the popover or the quick switcher closed it too, so while
        // the key is held its repeats land here. Handled, as an ignored key beeps.
        guard press.phase != .repeat else { return .handled }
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
      .onChange(of: hub.selection) {
        if let id = hub.selection { proxy.scrollTo(id) }
      }
    }
    .onActivation {
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  /// A window resized in the editor, or scrolled before it closed, can leave the selected tile out
  /// of view. A turn later, so the scroll starts from the restored offset.
  private func revealSelection(_ proxy: ScrollViewProxy) {
    DispatchQueue.main.async {
      if let id = hub.selection { proxy.scrollTo(id) }
    }
  }

  /// The columns an adaptive grid of `width` lays out, as `LazyVGrid` does: each at least the
  /// minimum wide, the gap between them, inside the inset.
  nonisolated static func columns(fitting width: CGFloat) -> Int {
    max(1, Int((width - 2 * inset + gap) / (minimumColumnWidth + gap)))
  }

  nonisolated static let chipSpacing: CGFloat = 6

  /// How many group chips, `widths` wide, fit a row `width` wide, and how many fold into a last
  /// chip `overflowWidth` wide. None with one group. A first chip too wide for the row folds too,
  /// so the row is never cut.
  nonisolated static func chips(
    widths: [CGFloat], overflowWidth: CGFloat, fitting width: CGFloat
  ) -> (shown: Int, folded: Int) {
    guard widths.count > 1 else { return (0, 0) }
    // The chips before the k-th, each with the gap after it.
    let lead = widths.reduce(into: [CGFloat(0)]) { $0.append($0.last! + $1 + chipSpacing) }
    if lead[widths.count] - chipSpacing <= width { return (widths.count, 0) }
    let shown = lead.indices.dropLast().last { lead[$0] + overflowWidth <= width } ?? 0
    return (shown, widths.count - shown)
  }

  nonisolated static let appIconSize: CGFloat = 36
  nonisolated static let appCountSpacing: CGFloat = 6
  /// 6 pt when the row has room; at most 20, enough for 5 icons and a two-digit "+<n>" on the
  /// narrowest tile.
  nonisolated static let appIconOverlap: ClosedRange<CGFloat> = 6...20

  /// How many of `count` app icons a row `width` wide shows, and how far they overlap: at most 5,
  /// overlapped no further than the row needs, and fewer only when even the tightest overlap
  /// doesn't fit. `countWidth(n)` is the width of "+n". Past one icon and its count, the row is cut.
  nonisolated static func appIcons(
    count: Int, countWidth: (Int) -> CGFloat, fitting width: CGFloat
  ) -> (shown: Int, overlap: CGFloat) {
    for shown in stride(from: min(5, count), through: 2, by: -1) {
      let rest = count - shown
      let countRoom = rest > 0 ? appCountSpacing + countWidth(rest) : 0
      // Whole points, so a fraction past the row's width can't clip the "+<n>".
      let overlap = ((appIconSize * CGFloat(shown) + countRoom - width) / CGFloat(shown - 1))
        .rounded(.up)
      if overlap <= appIconOverlap.upperBound {
        return (shown, max(overlap, appIconOverlap.lowerBound))
      }
    }
    return (min(1, count), appIconOverlap.lowerBound)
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

  @State private var isHovered = false

  private var canOpen: Bool { workspace.items.contains(where: \.isEnabled) }

  var body: some View {
    card
      .contentShape(.rect(cornerRadius: 16))
      .pointerStyle(.link)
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
      header
      Text(summary)
        .font(.callout)
        .foregroundStyle(.secondaryText)
        .lineLimit(1)
        .padding(.top, 14)
      GroupChips(workspace: workspace, hub: hub)
        // Reserved with one group too, so the hairlines line up along a row of tiles.
        .frame(minHeight: 22)
        .padding(.top, 10)
      Spacer(minLength: 14)
      Divider()
      actions
        .padding(.top, 14)
    }
    .padding(20)
    .frame(minHeight: 216, maxHeight: .infinity)
    .background {
      RoundedRectangle(cornerRadius: 16)
        .fill(Color(isSelected ? .cardSelected : .card))
        .overlay {
          // Less than the step from `card` to `card-selected`, so a hover can't pass for selection.
          if isHovered { RoundedRectangle(cornerRadius: 16).fill(.primary.opacity(0.03)) }
        }
    }
    .overlay {
      RoundedRectangle(cornerRadius: 16)
        .strokeBorder(isHovered ? Color.primary.opacity(0.3) : Color(.cardBorder))
    }
    .overlay {
      if isSelected {
        RoundedRectangle(cornerRadius: 16).strokeBorder(Color.accentColor, lineWidth: 2.5)
      }
    }
    .trackHover($isHovered)
  }

  private var header: some View {
    HStack(spacing: 12) {
      WorkspaceIconTile(
        icon: workspace.icon, color: workspace.iconColor, size: 44, symbolSize: 22
      )
      .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(workspace.name)
          .font(.tileTitle)
          .lineLimit(1)
        if isActive {
          HStack(spacing: 6) {
            Circle().fill(.green).frame(width: 7, height: 7)
            Text("Active")
          }
          .font(.callout)
          .foregroundStyle(.secondaryText)
        }
      }
      Spacer(minLength: 0)
      if let hotkey = workspace.hotkey {
        Text(hotkey.description)
          .font(.callout)
          .foregroundStyle(.secondaryText)
          .fixedSize()
      }
    }
  }

  private var actions: some View {
    HStack(spacing: 8) {
      AppIconRow(apps: workspace.apps)
      Button("Edit") { hub.edit(workspace.id) }
        .buttonStyle(.bordered)
        .capsuleHover()
        .accessibilityLabel(Text(verbatim: "Edit \(workspace.name)"))
      openButton
    }
    .buttonBorderShape(.capsule)
    .controlSize(.large)
    // As tall as the app icons, so a tile with no apps is as tall as the others.
    .frame(minHeight: 36)
  }

  @ViewBuilder private var openButton: some View {
    let button = Button("Open", systemImage: "play.fill") { hub.open(workspace) }
      .capsuleHover(isProminent: isSelected)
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

/// A tile's app icons, at most 5, then "+<n>" for the rest. They overlap only as far as the room
/// beside Edit and Open needs, and only past the tightest overlap do fewer show, so the count is
/// never cut.
private struct AppIconRow: View {
  let apps: [(item: Item, app: AppItem)]

  @State private var rowWidth: CGFloat?
  /// Each "+<n>" the row may show, by n.
  @State private var countWidths: [Int: CGFloat] = [:]

  var body: some View {
    // What "+<n>" reads after 5 icons, 4, and so on down to 1.
    let rests = (1..<max(1, apps.count)).suffix(5)
    // Nothing shows until the row and every count are measured, rather than a row cut for a frame.
    let fit: (shown: Int, overlap: CGFloat)? =
      if let rowWidth, rests.allSatisfy({ countWidths[$0] != nil }) {
        WorkspaceGrid.appIcons(
          count: apps.count, countWidth: { countWidths[$0]! }, fitting: rowWidth)
      } else {
        nil
      }
    HStack(spacing: WorkspaceGrid.appCountSpacing) {
      if let fit {
        HStack(spacing: -fit.overlap) {
          ForEach(apps.prefix(fit.shown), id: \.item.id) { _, app in
            AppIcon(url: app.url, size: WorkspaceGrid.appIconSize)
          }
        }
        if apps.count > fit.shown {
          count(apps.count - fit.shown)
        }
      }
    }
    .fixedSize()
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    .onGeometryChange(for: CGFloat.self) {
      $0.size.width
    } action: {
      rowWidth = $0
    }
    .background(alignment: .leading) {
      HStack {
        ForEach(rests, id: \.self) { rest in
          count(rest)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) {
              $0.size.width
            } action: {
              countWidths[rest] = $0
            }
        }
      }
      .hidden()
      .accessibilityHidden(true)
    }
    // Past even one icon and its count, Edit and Open keep their width.
    .clipped()
  }

  private func count(_ rest: Int) -> some View {
    Text(verbatim: "+\(rest)")
      .font(.callout)
      .foregroundStyle(.secondaryText)
  }
}

/// A tile's launch-group chips, each launching its group, on one line: those that don't fit fold
/// into a last "+<n>" chip whose menu lists them.
private struct GroupChips: View {
  let workspace: Workspace
  let hub: Hub

  @State private var widths: [LaunchGroup.ID: CGFloat] = [:]
  @State private var overflowWidth: CGFloat = 0
  @State private var rowWidth: CGFloat = 0

  var body: some View {
    let groups = workspace.groups
    let measured = groups.compactMap { widths[$0.id] }
    // Nothing shows until every chip is measured, rather than a row that overflows for a frame.
    let chips =
      measured.count == groups.count
      ? WorkspaceGrid.chips(widths: measured, overflowWidth: overflowWidth, fitting: rowWidth)
      : (shown: 0, folded: 0)
    HStack(spacing: WorkspaceGrid.chipSpacing) {
      ForEach(groups.prefix(chips.shown)) { chip($0) }
      if chips.folded > 0 {
        overflow(groups.suffix(chips.folded))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .onGeometryChange(for: CGFloat.self) {
      $0.size.width
    } action: {
      rowWidth = $0
    }
    .background(alignment: .leading) {
      // Every chip at its own width, and the widest "+<n>", unseen, for the row to fit.
      HStack {
        ForEach(groups) { group in
          chip(group)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) {
              $0.size.width
            } action: {
              widths[group.id] = $0
            }
        }
        overflow(groups[...])
          .fixedSize()
          .onGeometryChange(for: CGFloat.self) {
            $0.size.width
          } action: {
            overflowWidth = $0
          }
      }
      .hidden()
      .accessibilityHidden(true)
    }
    .buttonStyle(.bordered)
    .buttonBorderShape(.capsule)
    .controlSize(.small)
  }

  private func chip(_ group: LaunchGroup) -> some View {
    let canLaunch = group.items.contains(where: \.isEnabled)
    return Button(group.name, systemImage: "play.fill") { hub.open(workspace, group: group.id) }
      .imageScale(.small)
      .capsuleHover()
      .disabled(!canLaunch)
      .help(canLaunch ? "Launch Group" : "Turn on an app or tab in this group to open")
      .accessibilityLabel(Text(verbatim: "Launch \(group.name)"))
  }

  private func overflow(_ folded: ArraySlice<LaunchGroup>) -> some View {
    Menu {
      ForEach(folded) { group in
        Button(group.name, systemImage: "play.fill") { hub.open(workspace, group: group.id) }
          .disabled(!group.items.contains(where: \.isEnabled))
      }
    } label: {
      Text(verbatim: "+\(folded.count)")
    }
    .menuIndicator(.hidden)
    .capsuleHover()
    .accessibilityLabel("^[\(folded.count) more launch group](inflect: true)")
  }
}

/// A dashed tile that starts a workspace: New Workspace or Capture Current Session. It takes no
/// selection; the empty state shows the Capture tile selected, and ↩ clicks it.
struct NewTile: View {
  enum Kind { case newWorkspace, capture }

  let kind: Kind
  var isSelected = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 6) {
        Image(systemName: kind == .capture ? "camera.viewfinder" : "plus")
          .font(.system(size: 24, weight: .light))
          // One height for both symbols, so the two tiles' titles share a baseline.
          .frame(height: 28)
          .padding(.bottom, 2)
        Text(kind == .capture ? "Capture Current Session" : "New Workspace")
          .font(.title3.weight(.semibold))
          // Not `.primary`, which inside a coloured container is the container's colour.
          .foregroundStyle(Color.primary)
        Text(kind == .capture ? "Save what’s open now" : "Pick its apps and tabs")
        Text(verbatim: kind == .capture ? "⌥⌘N" : "⌘N")
          .font(.subheadline)
      }
      .foregroundStyle(.secondaryText)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .buttonStyle(HoverFillButtonStyle(cornerRadius: 16))
    .background {
      if isSelected {
        RoundedRectangle(cornerRadius: 16).fill(Color(.cardSelected))
      }
    }
    .overlay {
      if isSelected {
        RoundedRectangle(cornerRadius: 16).strokeBorder(Color.accentColor, lineWidth: 2.5)
      } else {
        RoundedRectangle(cornerRadius: 16)
          .strokeBorder(
            Color(nsColor: .separatorColor), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
      }
    }
  }
}

/// The grid with no workspaces: Capture Current Session, shown selected, and New Workspace.
struct EmptyWorkspaceGrid: View {
  let hub: Hub

  var body: some View {
    VStack(spacing: 28) {
      VStack(spacing: 6) {
        Text("Make your first workspace")
          .font(.title.bold())
        Text("A workspace opens one job’s apps and tabs in one click.")
          .foregroundStyle(.secondaryText)
      }
      .multilineTextAlignment(.center)
      HStack(spacing: 18) {
        NewTile(kind: .capture, isSelected: true) { hub.requestCapture(saveTo: nil) }
          .keyboardShortcut(.defaultAction)
          .frame(width: 314, height: 240)
        NewTile(kind: .newWorkspace) { hub.requestNewWorkspace() }
          .frame(width: 314, height: 240)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
