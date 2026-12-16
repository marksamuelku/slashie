import SwiftUI

/// The hub's editor for one workspace, which replaces the grid in the window: the header, the four
/// setting cards, then the launch groups as cards.
struct WorkspaceEditor: View {
  @Binding var workspace: Workspace
  @Bindable var hub: Hub

  @FocusState private var isNameFocused: Bool
  @FocusState private var focusedGroup: LaunchGroup.ID?
  @State private var displays = Display.connected()
  /// The content's width as if no scroll bar showed, which sets how many cards share a row.
  @State private var width: CGFloat = 0
  @State private var favicons: [String: NSImage] = [:]

  /// With one group the editor shows no group UI.
  private var isGrouped: Bool { workspace.groups.count > 1 }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          header
          CardRows(spacing: 14, columns: Self.settingColumns(width: width)) {
            BrowserProfileCard(browserProfile: $workspace.browserProfile, hub: hub)
            EditorCard("Hotkey", symbol: "keyboard") {
              HotkeyRecorder(
                owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey,
                hub: hub, alignment: .leading)
              Text("Works from any app.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            SwitchBehaviorCard(switchBehavior: $workspace.switchBehavior, hub: hub)
            WindowLayoutCard(workspace: workspace, hub: hub)
          }
          launchGroups
        }
        .padding(24)
      }
      // The scroll view's own width, scroll bar included: read inside it, a legacy scroll bar
      // that shows only for the narrower layout gave two layouts at one window width.
      .onGeometryChange(for: CGFloat.self) {
        $0.size.width - 48
      } action: {
        width = $0
      }
      // A new group lands at the end, maybe out of view. Scrolling and focusing in the same
      // update as the press that added it does neither: the new card isn't laid out yet.
      .onChange(of: hub.groupNameToFocus, initial: true) {
        guard let id = hub.groupNameToFocus else { return }
        hub.groupNameToFocus = nil
        Task {
          proxy.scrollTo(id, anchor: .top)
          focusedGroup = id
          // Asked for from the grid, the editor is still being pushed in, and a scroll made
          // during the push is dropped: the focused field stayed off-screen.
          try? await Task.sleep(for: .seconds(0.3))
          proxy.scrollTo(id, anchor: .top)
        }
      }
    }
    .onChange(of: focusedGroup) { hub.commitGroupName() }
    // A display plugged in or out shows in the target display pickers.
    .onReceive(
      NotificationCenter.default.publisher(
        for: NSApplication.didChangeScreenParametersNotification)
    ) { _ in
      displays = Display.connected()
    }
    .sheet(item: $hub.editingApp) { item in
      if case .app(let app) = item.kind {
        AppItemSheet(app: app) { updated in
          // Only what the sheet edits: a frame saved while it was open stays.
          workspace.updateItem(item.id) {
            guard case .app(var current) = $0.kind else { return }
            current.opens = updated.opens
            current.note = updated.note
            $0.kind = .app(current)
          }
        }
      }
    }
    .sheet(
      isPresented: Binding(
        get: { hub.addingTabTo != nil }, set: { if !$0 { hub.addingTabTo = nil } })
    ) {
      if let group = hub.addingTabTo {
        TabSheet { workspace.add([Item(kind: .tab($0))], to: group) }
      }
    }
    .confirmationDialog(
      // Verbatim: a group name never goes through a localized string, which reads Markdown.
      Text(verbatim: "Delete “\(hub.pendingGroupDeletion?.name ?? "")”?"),
      isPresented: Binding(
        get: { hub.pendingGroupDeletion != nil },
        set: { if !$0 { hub.pendingGroupDeletion = nil } }),
      presenting: hub.pendingGroupDeletion
    ) { group in
      Button("Delete Group", role: .destructive) { hub.deleteGroup(group.id) }
    } message: { group in
      Text(verbatim: "Its items move to “\(workspace.heir(of: group.id)?.name ?? "")”.")
    }
  }

  private var header: some View {
    HStack(spacing: 16) {
      IconPicker(icon: $workspace.icon, size: 56)
      VStack(alignment: .leading, spacing: 2) {
        TextField("Workspace Name", text: $hub.nameDraft)
          .textFieldStyle(.plain)
          .font(.largeTitle.bold())
          .focused($isNameFocused)
          .onSubmit { hub.commitName() }
          .onChange(of: isNameFocused) { if !isNameFocused { hub.commitName() } }
        if let nameError = hub.nameError {
          Label(nameError.message, systemImage: "exclamationmark.circle")
            .font(.callout)
            .foregroundStyle(.red)
        } else if hub.activeWorkspace == workspace.id {
          HStack(spacing: 6) {
            Circle().fill(.green).frame(width: 7, height: 7)
            Text("Active")
          }
          .font(.callout)
          .foregroundStyle(.secondary)
        }
      }
    }
  }

  private var launchGroups: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(isGrouped ? "Launch Groups" : "Apps and Tabs")
          .font(.title3.weight(.semibold))
        Spacer()
        if isGrouped {
          Button("New Launch Group", systemImage: "plus", action: hub.addGroup)
            .buttonStyle(.borderless)
        }
      }
      CardRows(
        spacing: 16, columns: Self.groupColumns(groups: workspace.groups.count, width: width)
      ) {
        ForEach(workspace.groups) { group in
          LaunchGroupCard(
            group: group, workspace: $workspace, hub: hub, displays: displays,
            favicons: favicons, focusedGroup: $focusedGroup
          )
          .id(group.id)
        }
      }
    }
    .padding(.top, 8)
    .task(id: faviconRequest) { favicons = await Favicons.images(for: faviconRequest) }
  }

  private var faviconRequest: FaviconRequest {
    FaviconRequest(
      profile: workspace.browserProfile, pages: workspace.tabs.map(\.tab.url.absoluteString))
  }

  /// Four setting cards to a row, two below 1000 pt.
  nonisolated static func settingColumns(width: CGFloat) -> Int { width >= 1000 ? 4 : 2 }

  /// Two group cards to a row from 1000 pt; one group's card fills the row.
  nonisolated static func groupColumns(groups: Int, width: CGFloat) -> Int {
    groups > 1 && width >= 1000 ? 2 : 1
  }

  /// "<n> apps · <n> tabs · <n> launch groups"; the group count is left out with one group.
  nonisolated static func subtitle(_ workspace: Workspace) -> String {
    let counts = String(
      AttributedString(
        localized:
          "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
      ).characters)
    guard workspace.groups.count > 1 else { return counts }
    let groups = String(
      AttributedString(
        localized: "^[\(workspace.groups.count) launch group](inflect: true)"
      ).characters)
    return "\(counts) · \(groups)"
  }
}

/// A setting card in the editor: a heading, then the card's control, its line and any warning.
struct EditorCard<Content: View>: View {
  let title: LocalizedStringKey
  let symbol: String
  @ViewBuilder let content: Content

  init(_ title: LocalizedStringKey, symbol: String, @ViewBuilder content: () -> Content) {
    self.title = title
    self.symbol = symbol
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      // One line, shrinking a little where a legacy scroll bar narrows the cards: wrapped, a
      // heading pushed its card's control below the others in the row.
      Label(title, systemImage: symbol)
        .font(.callout.weight(.semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.9)
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .padding(.vertical, 12)
    .padding(.horizontal, 14)
    .cardBackground(cornerRadius: 14)
  }
}

extension View {
  /// `DESIGN.md`'s card: the `card` fill and `card-border` hairline.
  func cardBackground(cornerRadius: CGFloat) -> some View {
    background {
      RoundedRectangle(cornerRadius: cornerRadius).fill(Color(.card))
    }
    .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(Color(.cardBorder)))
  }
}

/// Cards laid out `columns` to a row, of equal width, each as tall as the tallest in its
/// row. A card fills the height it is given only if it is flexible (`maxHeight: .infinity`).
struct CardRows: Layout {
  let spacing: CGFloat
  let columns: Int

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions().width
    let heights = rows(width: width, subviews: subviews).map(\.height)
    return CGSize(
      width: width,
      height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0)))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let cell = cellWidth(bounds.width)
    var y = bounds.minY
    for row in rows(width: bounds.width, subviews: subviews) {
      for (column, subview) in row.subviews.enumerated() {
        subview.place(
          at: CGPoint(x: bounds.minX + CGFloat(column) * (cell + spacing), y: y),
          proposal: ProposedViewSize(width: cell, height: row.height))
      }
      y += row.height + spacing
    }
  }

  private func cellWidth(_ width: CGFloat) -> CGFloat {
    let count = CGFloat(columns)
    return (width - spacing * (count - 1)) / count
  }

  private func rows(width: CGFloat, subviews: Subviews) -> [(
    subviews: Subviews.SubSequence, height: CGFloat
  )] {
    let count = columns
    let cell = ProposedViewSize(width: cellWidth(width), height: nil)
    return stride(from: 0, to: subviews.count, by: count).map { start in
      let row = subviews[start..<min(start + count, subviews.count)]
      return (row, row.map { $0.sizeThatFits(cell).height }.max() ?? 0)
    }
  }
}
