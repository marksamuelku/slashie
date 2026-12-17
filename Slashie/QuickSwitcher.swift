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

    /// A disabled workspace row still takes the selection, dimmed, so ⌘E can reach it: editing
    /// is how its items get turned on. A disabled group or command is skipped.
    var isSelectable: Bool {
      if case .workspace = self { true } else { isEnabled }
    }
  }

  enum Direction {
    case up, down
  }

  /// The workspaces (in sidebar order), then the launch groups, then the commands. An empty query
  /// lists everything but the launch groups. Focus Mode keeps workspace `active`, so it needs one
  /// still listed, and Accessibility to hide.
  static func results(
    for query: String, workspaces: [Workspace], active: Workspace.ID?,
    isAccessibilityGranted: Bool
  ) -> [Row] {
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
    var rows = ranked(workspaces, query) { [$0.name] }.map(Row.workspace)
    if !query.isEmpty {
      rows += ranked(groups, query) { [$0.group.name, $0.workspace.name] }
        .map { .group($0.group, in: $0.workspace) }
    }
    return rows
      + ranked(Command.allCases, query) { [$0.name] }
      .map { .command($0, disabledReason: $0 == .focusMode ? focusModeReason : nil) }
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

  /// The first enabled row, else the first dimmed workspace, or none.
  static func firstSelection(in rows: [Row]) -> Row.ID? {
    (rows.first(where: \.isEnabled) ?? rows.first(where: \.isSelectable))?.id
  }

  /// The next selectable row from `selection` that way; at either end the selection stays. A
  /// selection no longer listed goes to the first selection.
  static func move(_ selection: Row.ID?, _ direction: Direction, in rows: [Row]) -> Row.ID? {
    guard let index = rows.firstIndex(where: { $0.id == selection }) else {
      return firstSelection(in: rows)
    }
    let ahead = direction == .down ? Array(rows[(index + 1)...]) : rows[..<index].reversed()
    return ahead.first(where: \.isSelectable)?.id ?? selection
  }

  /// The workspace ⌘E edits: the selected row's, none while a group or command is selected.
  static func workspaceToEdit(_ selection: Row.ID?, in rows: [Row]) -> Workspace? {
    for case .workspace(let workspace) in rows where Row.ID.workspace(workspace.id) == selection {
      return workspace
    }
    return nil
  }
}
