import SwiftUI

/// The popover's list: the workspaces that match the text, the one whose actions show, and the
/// keyboard's highlight.
struct PopoverList {
  enum Entry: Hashable {
    case workspace(Workspace.ID)
    /// Shows what the last open left out.
    case review(Workspace.ID)
    case group(LaunchGroup.ID, in: Workspace.ID)
    case edit(Workspace.ID)

    var workspace: Workspace.ID {
      switch self {
      case .workspace(let id), .review(let id), .group(_, in: let id), .edit(let id): id
      }
    }
  }

  enum Direction { case up, down }

  var query = ""
  private(set) var expanded: Workspace.ID?
  private(set) var highlight: Entry?

  /// The best match first; in saved order with no text.
  func matches(in workspaces: [Workspace]) -> [Workspace] {
    NameMatch.ranked(workspaces, query) { [$0.name] }
  }

  /// What a row's disclosure shows: Review… when something of it failed to open, its groups, when it
  /// has several, then Edit Workspace.
  static func actions(of workspace: Workspace, hasFailures: Bool) -> [Entry] {
    (hasFailures ? [.review(workspace.id)] : [])
      + (workspace.groups.count > 1 ? workspace.groups.map { .group($0.id, in: workspace.id) } : [])
      + [.edit(workspace.id)]
  }

  /// The rows and the expanded row's actions, from the top. `failing` are the workspaces with
  /// something that failed to open.
  func entries(in workspaces: [Workspace], failing: Set<Workspace.ID>) -> [Entry] {
    matches(in: workspaces).flatMap {
      [.workspace($0.id)]
        + ($0.id == expanded
          ? Self.actions(of: $0, hasFailures: failing.contains($0.id)) : [])
    }
  }

  /// After the text changes: the workspace whose full name it is, even with nothing on, so ↩ never
  /// opens one the person didn't name. Else the first match that can open, else the first match, so
  /// → still reaches its actions. None with no text.
  mutating func highlightFirstMatch(in workspaces: [Workspace]) {
    let matches = query.oneLine.isEmpty ? [] : matches(in: workspaces)
    let first =
      WorkspaceLink.workspace(named: query, among: matches)
      ?? matches.first(where: \.canOpen) ?? matches.first
    highlight = first.map { .workspace($0.id) }
  }

  /// At either end the highlight stays. With none, or one no longer listed, it goes to the first row.
  mutating func move(
    _ direction: Direction, in workspaces: [Workspace], failing: Set<Workspace.ID>
  ) {
    let entries = entries(in: workspaces, failing: failing)
    guard let index = entries.firstIndex(where: { $0 == highlight }) else {
      highlight = entries.first
      return
    }
    let next = direction == .down ? index + 1 : index - 1
    if entries.indices.contains(next) { highlight = entries[next] }
  }

  /// Shows the actions of `id` in place of any other row's, or hides them. A highlight on an action
  /// that goes moves to its row.
  mutating func toggleActions(of id: Workspace.ID) {
    expanded = expanded == id ? nil : id
    if let workspace = highlight?.workspace, workspace != expanded {
      highlight = .workspace(workspace)
    }
  }

  /// → in the field. False when the key is the caret's.
  mutating func showActions(isCaretAtEnd: Bool) -> Bool {
    guard isCaretAtEnd, case .workspace(let id) = highlight, id != expanded else { return false }
    toggleActions(of: id)
    return true
  }

  /// ← in the field. False when the key is the caret's.
  mutating func hideActions() -> Bool {
    guard let expanded, highlight?.workspace == expanded else { return false }
    toggleActions(of: expanded)
    return true
  }
}

/// The menu bar item's window: every workspace as a row, filtered; a click opens it.
struct MenuBarPopover: View {
  let hub: Hub
  let dismiss: () -> Void

  @State private var list = PopoverList()
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings

  /// The stock `.accessoryBar` button's own leading inset, which the field and the rows copy so
  /// that their symbols line up with the footer's.
  fileprivate static let inset: CGFloat = 12
  private static let maxListHeight: CGFloat = 420

  var body: some View {
    let matches = list.matches(in: hub.store.workspaces)
    ScrollViewReader { proxy in
      VStack(spacing: 10) {
        searchField(proxy)

        ScrollView {
          if matches.isEmpty {
            Text(
              verbatim: hub.store.workspaces.isEmpty
                ? "No workspaces yet. Create one in the Slashie window."
                : "No workspaces match “\(list.query)”."
            )
            .font(.callout)
            .foregroundStyle(.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
          }
          VStack(spacing: 2) {
            ForEach(matches) { workspace in
              VStack(spacing: 2) {
                row(workspace)
                if list.expanded == workspace.id {
                  ForEach(
                    PopoverList.actions(
                      of: workspace, hasFailures: !hub.failures(in: workspace).isEmpty),
                    id: \.self
                  ) {
                    action($0, of: workspace)
                  }
                }
              }
              // What showing the actions scrolls to. No taller than the list: a target that already
              // fills the list doesn't scroll, even with its row out of view.
              .background(alignment: .top) {
                Color.clear.frame(maxHeight: Self.maxListHeight).id(Self.blockID(workspace.id))
              }
            }
          }
        }
        .frame(maxHeight: Self.maxListHeight)
        .fixedSize(horizontal: false, vertical: true)
        // With "Show scroll bars: Always", a visible scroller takes its width from the rows, which
        // then no longer line up with the field and the footer.
        .scrollIndicators(.never)
        .onChange(of: list.expanded) { revealActions(proxy) }

        Divider()
        footer
      }
      .padding(12)
      .frame(width: 400)
    }
    .onAppear { hub.reached.insert(.menuBarPopover) }
  }

  private func searchField(_ proxy: ScrollViewProxy) -> some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      TextField("Jump to Workspace…", text: $list.query)
        .textFieldStyle(.plain)
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
          guard !isComposing else { return .ignored }
          let workspaces = hub.store.workspaces
          list.move(
            press.key == .upArrow ? .up : .down, in: workspaces,
            failing: Set(workspaces.filter { !hub.failures(in: $0).isEmpty }.map(\.id)))
          reveal(proxy)
          return .handled
        }
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { press in
          // With a modifier, they select text or move the caret by a word or a line.
          guard !isComposing,
            press.modifiers.isDisjoint(with: [.shift, .control, .option, .command])
          else { return .ignored }
          let isHandled =
            press.key == .rightArrow
            ? list.showActions(isCaretAtEnd: isCaretAtEnd) : list.hideActions()
          guard isHandled else { return .ignored }
          reveal(proxy)
          return .handled
        }
        // Not onSubmit: a submitted field selects its text, so after a beep → would move the caret
        // and the next letter would replace the search. \u{3} is the keypad's Enter.
        .onKeyPress(keys: [.return, "\u{3}"]) { press in
          guard !isComposing else { return .ignored }
          // A ↩ still held from the window before this one mustn't open anything here.
          if press.phase == .down { runHighlight() }
          return .handled
        }
        .onChange(of: list.query) {
          list.highlightFirstMatch(in: hub.store.workspaces)
          reveal(proxy)
        }
    }
    .padding(.horizontal, Self.inset)
    .frame(height: 28)
    .background(.quaternary, in: .rect(cornerRadius: 7))
  }

  private var fieldEditor: NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }

  /// Whether an input method is composing text: its arrows pick a candidate and its ↩ accepts one.
  private var isComposing: Bool { fieldEditor?.hasMarkedText() == true }

  private var isCaretAtEnd: Bool {
    guard let editor = fieldEditor else { return false }
    return editor.selectedRange() == NSRange(location: editor.string.utf16.count, length: 0)
  }

  /// On the next turn: rows that just appeared aren't laid out yet, and the scroll would go by the
  /// old ones.
  private func reveal(_ proxy: ScrollViewProxy) {
    DispatchQueue.main.async {
      if let highlight = list.highlight { proxy.scrollTo(highlight) }
    }
  }

  /// On the next turn, as `reveal`. One scroll, as the last one in a turn wins.
  private func revealActions(_ proxy: ScrollViewProxy) {
    DispatchQueue.main.async {
      guard let id = list.expanded else { return }
      proxy.scrollTo(Self.blockID(id))
    }
  }

  private static func blockID(_ id: Workspace.ID) -> String { "block-\(id)" }

  private func row(_ workspace: Workspace) -> some View {
    let entry = PopoverList.Entry.workspace(workspace.id)
    return WorkspaceRow(
      workspace: workspace, isActive: hub.activeWorkspace == workspace.id,
      failures: hub.failures(in: workspace).count,
      isHighlighted: list.highlight == entry, isExpanded: list.expanded == workspace.id,
      open: { run(entry, of: workspace) }, toggleActions: { list.toggleActions(of: workspace.id) }
    )
    .contextMenu {
      Button("Open Workspace") { run(entry, of: workspace) }
        .disabled(!workspace.canOpen)
      Button("Edit Workspace") { run(.edit(workspace.id), of: workspace) }
    }
    .id(entry)
  }

  @ViewBuilder private func action(_ entry: PopoverList.Entry, of workspace: Workspace) -> some View
  {
    let group = workspace.groups.first { .group($0.id, in: workspace.id) == entry }
    let canRun = group?.canOpen ?? true
    let (title, symbol, label): (String, String, String) =
      switch entry {
      case .review: ("Review…", "exclamationmark.circle", "Review what failed in \(workspace.name)")
      case .group:
        (group?.name ?? "", "play.fill", "Launch \(group?.name ?? "")")
      case .workspace, .edit: ("Edit Workspace", "pencil", "Edit \(workspace.name)")
      }
    Button {
      run(entry, of: workspace)
    } label: {
      HStack(spacing: 8) {
        Image(systemName: symbol)
          .imageScale(group == nil ? .medium : .small)
          .frame(width: 14)
        Text(verbatim: title).lineLimit(1)
        Spacer(minLength: 0)
      }
      // As the row's name: opacity alone barely dims primary text on glass.
      .foregroundStyle(canRun ? .primary : .secondary)
      .padding(.horizontal, Self.inset)
      .frame(minHeight: 28)
    }
    .buttonStyle(
      PopoverRowStyle(canOpen: canRun, isHighlighted: list.highlight == entry)
    )
    .disabled(!canRun)
    .help(canRun ? "" : "Turn on an app or tab in this group to open")
    .accessibilityLabel(Text(verbatim: label))
    .padding(.leading, WorkspaceRow.nameLeading - Self.inset)
    .id(entry)
  }

  private func runHighlight() {
    guard let highlight = list.highlight,
      let workspace = hub.store.workspaces.first(where: { $0.id == highlight.workspace })
    else { return NSSound.beep() }
    run(highlight, of: workspace)
  }

  /// Beeps for a row or a group with nothing on: ↩ has no button to grey out.
  private func run(_ entry: PopoverList.Entry, of workspace: Workspace) {
    switch entry {
    case .workspace:
      guard workspace.canOpen else { return NSSound.beep() }
      hub.open(workspace)
    case .group(let id, _):
      guard workspace.groups.first(where: { $0.id == id })?.canOpen == true else {
        return NSSound.beep()
      }
      hub.open(workspace, group: id)
    case .edit, .review:
      openWindow(id: "hub")
      NSApp.bringForward()
      // With a sheet up, the window behind it would change to another workspace's editor.
      if !hub.isPresenting {
        if entry == .edit(workspace.id) { hub.edit(workspace.id) } else { hub.review(workspace.id) }
      }
    }
    dismiss()
  }

  private var footer: some View {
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
      .pointerStyle(.link)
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
      .pointerStyle(.link)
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
      .pointerStyle(.link)
    }
    .buttonStyle(.accessoryBar)
  }
}

private struct WorkspaceRow: View {
  let workspace: Workspace
  let isActive: Bool
  /// How many items its last opens left out.
  let failures: Int
  let isHighlighted: Bool
  let isExpanded: Bool
  let open: () -> Void
  let toggleActions: () -> Void

  private static let iconSize: CGFloat = 32
  private static let iconSpacing: CGFloat = 10
  private static let disclosureWidth: CGFloat = 32
  /// Where the name starts, which a row's actions are indented to.
  static let nameLeading = MenuBarPopover.inset + iconSize + iconSpacing

  var body: some View {
    let failed = Text("^[\(failures) item](inflect: true) failed")
    let counts = Text(
      "^[\(workspace.apps.count) app](inflect: true) · ^[\(workspace.tabs.count) tab](inflect: true)"
    )
    let status =
      switch (isActive, failures > 0) {
      case (true, true): Text("Active, \(failed)")
      case (true, false): Text("Active")
      case (false, true): failed
      case (false, false): counts
      }
    Button(action: open) {
      HStack(spacing: Self.iconSpacing) {
        WorkspaceIconTile(
          icon: workspace.icon, color: workspace.iconColor, size: Self.iconSize, symbolSize: 16)
        VStack(alignment: .leading, spacing: 2) {
          Text(workspace.name)
            .font(.headline)
            // Opacity alone barely dims primary text on glass.
            .foregroundStyle(workspace.canOpen ? .primary : .secondary)
          HStack(spacing: 5) {
            if isActive {
              Circle().fill(.green).frame(width: 7, height: 7)
              Text("Active")
              if failures > 0 { Text(verbatim: "·") }
            }
            if failures > 0 {
              // The colour stays on the symbol: red text is under 4.5:1 on glass.
              Image(systemName: "exclamationmark.circle").foregroundStyle(.red)
              failed
            } else if !isActive {
              counts
            }
          }
          .foregroundStyle(workspace.canOpen ? .secondaryText : .secondary)
          .font(.subheadline)
        }
        .lineLimit(1)
        Spacer(minLength: 0)
        if let hotkey = workspace.hotkey {
          Text(hotkey.description)
            .font(.callout)
            .foregroundStyle(workspace.canOpen ? .secondaryText : .secondary)
            .fixedSize()
        }
      }
      .padding(.leading, MenuBarPopover.inset)
      .padding(.trailing, Self.disclosureWidth)
      .frame(minHeight: 48)
    }
    .buttonStyle(
      PopoverRowStyle(canOpen: workspace.canOpen, isHighlighted: isHighlighted)
    )
    .disabled(!workspace.canOpen)
    .help(
      workspace.canOpen ? "Open this workspace’s apps and tabs" : "Turn on an app or tab to open"
    )
    .accessibilityLabel(Text(verbatim: "Open \(workspace.name)"))
    .accessibilityValue(
      workspace.hotkey.map { status + Text(verbatim: ", \($0.description)") } ?? status
    )
    // Over the row's button, not in it: a click here opens nothing, and it works on a dimmed row.
    .overlay(alignment: .trailing) {
      Button(action: toggleActions) {
        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
          .fontWeight(.medium)
          .foregroundStyle(.secondaryText)
          .frame(width: Self.disclosureWidth)
          .frame(maxHeight: .infinity)
          .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .pointerStyle(.link)
      .focusable(false)
      .help(isExpanded ? "Hide Actions" : "Show Actions")
      .accessibilityLabel(
        Text(verbatim: "\(isExpanded ? "Hide" : "Show") Actions for \(workspace.name)")
      )
      // An Accessibility hit test takes the first element at a point, not the topmost: without
      // this, the chevron's place answers as the row, and pressing it opens the workspace.
      .accessibilitySortPriority(1)
    }
    // Keeps the chevron's priority inside its row, or every chevron comes before every row.
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Text(verbatim: workspace.name))
  }
}

/// A row or an action: no fill at rest, one on hover and a stronger one while pressed. Dimmed when
/// it can't open, except its ring.
struct PopoverRowStyle: ButtonStyle {
  let canOpen: Bool
  let isHighlighted: Bool

  func makeBody(configuration: Configuration) -> some View {
    Row(configuration: configuration, canOpen: canOpen, isHighlighted: isHighlighted)
  }

  private struct Row: View {
    let configuration: Configuration
    let canOpen: Bool
    let isHighlighted: Bool

    @State private var isHovered = false

    var body: some View {
      let shape = RoundedRectangle(cornerRadius: 6)
      configuration.label
        .opacity(canOpen ? 1 : 0.5)
        .background {
          if let fill = PopoverRowStyle.fill(
            canOpen: canOpen, isHovered: isHovered, isPressed: configuration.isPressed)
          {
            shape.fill(fill)
          }
        }
        .overlay {
          if isHighlighted { shape.strokeBorder(Color.accentColor, lineWidth: 2) }
        }
        .contentShape(shape)
        .trackHover($isHovered)
        .pointerStyle(canOpen ? .link : .default)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
        // Tab goes from the field to the footer: ↓ and ↑ reach the rows.
        .focusable(false)
    }
  }

  nonisolated static func fill(canOpen: Bool, isHovered: Bool, isPressed: Bool) -> Color? {
    guard canOpen else { return nil }
    // The footer's stock buttons set the strength; the system's fills are all fainter than theirs.
    if isPressed { return .primary.opacity(0.24) }
    return isHovered ? .primary.opacity(0.14) : nil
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
