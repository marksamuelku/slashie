import Foundation

/// What the quick switcher lists for a query, and how its selection moves.
enum QuickSwitcher {
  enum Command: CaseIterable {
    case newWorkspace, captureSession, focusMode, openSettings, openSlashieWindow

    var name: String {
      switch self {
      case .newWorkspace: "New Workspace"
      case .captureSession: "Capture Current Session"
      case .focusMode: "Focus Mode: Hide Other Workspaces"
      case .openSettings: "Open Settings"
      case .openSlashieWindow: "Open Slashie Window"
      }
    }

    var symbol: String {
      switch self {
      case .newWorkspace: "plus.square"
      case .captureSession: "camera.viewfinder"
      case .focusMode: "eye.slash"
      case .openSettings: "gearshape"
      case .openSlashieWindow: "macwindow"
      }
    }

    /// The app's own menu shortcut, shown for reference: the switcher doesn't register it.
    var shortcut: String? {
      switch self {
      case .newWorkspace: "⌘N"
      case .captureSession: "⌥⌘N"
      case .openSettings: "⌘,"
      case .focusMode, .openSlashieWindow: nil
      }
    }
  }

  enum Row: Identifiable {
    case workspace(Workspace)
    case group(LaunchGroup, in: Workspace)
    /// A command that can't run carries why.
    case command(Command, disabledReason: String?)

    enum ID: Hashable {
      case workspace(Workspace.ID)
      case group(LaunchGroup.ID)
      case command(Command)
    }

    var id: ID {
      switch self {
      case .workspace(let workspace): .workspace(workspace.id)
      case .group(let group, _): .group(group.id)
      case .command(let command, _): .command(command)
      }
    }

    /// Why the row can't run, its tooltip and accessibility hint; nil when it can. A workspace or
    /// group opens only with an item turned on.
    var disabledReason: String? {
      switch self {
      case .workspace(let workspace):
        workspace.items.contains(where: \.isEnabled) ? nil : "Nothing turned on to open"
      case .group(let group, _):
        group.items.contains(where: \.isEnabled) ? nil : "Nothing turned on to open"
      case .command(_, let reason): reason
      }
    }

    var isEnabled: Bool { disabledReason == nil }

    /// A disabled workspace tile still takes the selection, dimmed, so Edit can reach it: editing
    /// is how its items get turned on. A disabled chip is skipped.
    var isSelectable: Bool {
      if case .workspace = self { true } else { isEnabled }
    }
  }

  /// Each section's rows, in the order the panel lists them.
  struct Results {
    var workspaces: [Row]
    var groups: [Row]
    var commands: [Row]

    /// The launch groups and commands, shown as chips under the workspace tiles.
    var chips: [Row] { groups + commands }
    var rows: [Row] { workspaces + chips }
  }

  enum Direction {
    case left, right, up, down
  }

  /// `workspaces` in sidebar order. An empty query lists everything but the launch groups. Focus
  /// Mode keeps workspace `active`, so it needs one still listed, and Accessibility to hide.
  static func results(
    for query: String, workspaces: [Workspace], active: Workspace.ID?,
    isAccessibilityGranted: Bool
  ) -> Results {
    let query = query.trimmingCharacters(in: .whitespaces)
    let focusModeReason: String? =
      if !workspaces.contains(where: { $0.id == active }) {
        "Open a workspace first"
      } else if !isAccessibilityGranted {
        "Needs Accessibility"
      } else {
        nil
      }
    let groups = workspaces.filter { $0.groups.count >= 2 }
      .flatMap { workspace in workspace.groups.map { (group: $0, workspace: workspace) } }
    return Results(
      workspaces: ranked(workspaces, query) { [$0.name] }.map(Row.workspace),
      groups: query.isEmpty
        ? []
        : ranked(groups, query) { [$0.group.name, $0.workspace.name] }
          .map { .group($0.group, in: $0.workspace) },
      commands: ranked(Command.allCases, query) { [$0.name] }
        .map { .command($0, disabledReason: $0 == .focusMode ? focusModeReason : nil) })
  }

  /// The items with a name matching `query`: names starting with it, then names with a word
  /// starting with it, then names containing it, each in the order given. An item with several
  /// names ranks by its best.
  private static func ranked<Item>(_ items: [Item], _ query: String, names: (Item) -> [String])
    -> [Item]
  {
    guard !query.isEmpty else { return items }
    return items.enumerated()
      .compactMap { offset, item -> (rank: Int, offset: Int, item: Item)? in
        names(item).compactMap { rank($0, query) }.min().map { ($0, offset, item) }
      }
      .sorted { ($0.rank, $0.offset) < ($1.rank, $1.offset) }
      .map(\.item)
  }

  /// 0 for a prefix, 1 for a word start, 2 for anywhere else, nil for no match.
  private static func rank(_ name: String, _ query: String) -> Int? {
    var best: Int?
    var start = name.startIndex
    while let found = name.range(
      of: query, options: [.caseInsensitive, .diacriticInsensitive], range: start..<name.endIndex)
    {
      if found.lowerBound == name.startIndex { return 0 }
      let before = name[name.index(before: found.lowerBound)]
      if !before.isLetter && !before.isNumber { return 1 }
      best = 2
      start = name.index(after: found.lowerBound)
    }
    return best
  }

  /// The first enabled row, else the first dimmed tile, or none.
  static func firstSelection(in rows: [Row]) -> Row.ID? {
    (rows.first(where: \.isEnabled) ?? rows.first(where: \.isSelectable))?.id
  }

  /// Whether an arrow key in the search field moves the selection. While the query has text, ←→
  /// move the caret, so a typo can be fixed, except a bare ← at its start and → at its end with
  /// nothing selected, so the rest of a row stays in reach. Only spaces count as empty, as
  /// `results` trims them. A `caret` not known counts as inside the text.
  static func arrowMovesSelection(
    _ direction: Direction, query: String, caret: Range<String.Index>?, hasModifier: Bool
  ) -> Bool {
    if direction == .up || direction == .down || query.trimmingCharacters(in: .whitespaces).isEmpty
    {
      return true
    }
    guard !hasModifier, let caret, caret.isEmpty else { return false }
    return direction == .left
      ? caret.lowerBound == query.startIndex : caret.upperBound == query.endIndex
  }

  /// The next selectable row from `selection`, over the tiles' row and the chips' rows as they wrap
  /// (`frames`, laid out). ←→ stay in the row; ↑↓ go to the next row with a selectable one, onto
  /// the one nearest across. With none that way the selection stays; a selection no longer listed
  /// goes to the first selection.
  static func move(
    _ selection: Row.ID?, _ direction: Direction, in results: Results,
    frames: [Row.ID: CGRect]
  ) -> Row.ID? {
    // Chips not laid out yet count as one row.
    let chipRows = Dictionary(grouping: results.chips) { frames[$0.id]?.minY ?? 0 }
      .sorted { $0.key < $1.key }.map(\.value)
    let rows = ([results.workspaces] + chipRows).filter { !$0.isEmpty }
    guard let selection,
      let rowIndex = rows.firstIndex(where: { $0.contains { $0.id == selection } }),
      let index = rows[rowIndex].firstIndex(where: { $0.id == selection })
    else { return firstSelection(in: results.rows) }
    let row = rows[rowIndex]
    switch direction {
    case .left, .right:
      let ahead = direction == .right ? Array(row[(index + 1)...]) : row[..<index].reversed()
      return ahead.first(where: \.isSelectable)?.id ?? selection
    case .up, .down:
      let ahead = direction == .down ? Array(rows[(rowIndex + 1)...]) : rows[..<rowIndex].reversed()
      let x = frames[selection]?.midX ?? 0
      let distance = { (row: Row) in abs((frames[row.id]?.midX ?? 0) - x) }
      return ahead.lazy.map { $0.filter(\.isSelectable) }.first { !$0.isEmpty }?
        .min { distance($0) < distance($1) }?.id ?? selection
    }
  }

  /// The workspace "Edit <workspace>…" and ⌘E edit: the selected tile's, none while a chip is
  /// selected.
  static func workspaceToEdit(_ selection: Row.ID?, in results: Results) -> Workspace? {
    for case .workspace(let workspace) in results.workspaces
    where Row.ID.workspace(workspace.id) == selection {
      return workspace
    }
    return nil
  }
}
