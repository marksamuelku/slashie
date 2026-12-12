import Foundation

/// What the quick switcher lists for a query, and how its selection moves.
enum QuickSwitcher {
  enum Command: CaseIterable {
    case newWorkspace, openSettings, openSlashieWindow

    var name: String {
      switch self {
      case .newWorkspace: "New Workspace"
      case .openSettings: "Open Settings"
      case .openSlashieWindow: "Open Slashie Window"
      }
    }

    var symbol: String {
      switch self {
      case .newWorkspace: "plus.square"
      case .openSettings: "gearshape"
      case .openSlashieWindow: "macwindow"
      }
    }

    /// The app's own menu shortcut, shown for reference: the switcher doesn't register it.
    var shortcut: String? {
      switch self {
      case .newWorkspace: "⌘N"
      case .openSettings: "⌘,"
      case .openSlashieWindow: nil
      }
    }
  }

  enum Row: Equatable, Identifiable {
    case workspace(Workspace)
    case command(Command)

    enum ID: Hashable {
      case workspace(Workspace.ID)
      case command(Command)
    }

    var id: ID {
      switch self {
      case .workspace(let workspace): .workspace(workspace.id)
      case .command(let command): .command(command)
      }
    }

    /// A workspace opens only with an item turned on.
    var isEnabled: Bool {
      switch self {
      case .workspace(let workspace): workspace.items.contains(where: \.isEnabled)
      case .command: true
      }
    }
  }

  struct Results: Equatable {
    var workspaces: [Workspace]
    var commands: [Command]

    /// In the order the panel lists them.
    var rows: [Row] { workspaces.map(Row.workspace) + commands.map(Row.command) }
  }

  /// `workspaces` in sidebar order. An empty query lists everything.
  static func results(for query: String, workspaces: [Workspace]) -> Results {
    let query = query.trimmingCharacters(in: .whitespaces)
    return Results(
      workspaces: ranked(workspaces, query, name: \.name),
      commands: ranked(Command.allCases, query, name: \.name))
  }

  /// The items whose name matches `query`: names starting with it, then names with a word
  /// starting with it, then names containing it, each in the order given.
  private static func ranked<Item>(_ items: [Item], _ query: String, name: (Item) -> String)
    -> [Item]
  {
    guard !query.isEmpty else { return items }
    return items.enumerated()
      .compactMap { offset, item -> (rank: Int, offset: Int, item: Item)? in
        rank(name(item), query).map { ($0, offset, item) }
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

  /// The first enabled row, or none when every row is disabled.
  static func firstSelection(in rows: [Row]) -> Row.ID? {
    rows.first(where: \.isEnabled)?.id
  }

  /// The next enabled row up (`step` -1) or down (1) from `selection`. With none that way the
  /// selection stays; a selection no longer listed goes to the first enabled row.
  static func move(_ selection: Row.ID?, by step: Int, in rows: [Row]) -> Row.ID? {
    guard let index = rows.firstIndex(where: { $0.id == selection }) else {
      return firstSelection(in: rows)
    }
    let ahead = step > 0 ? Array(rows[(index + 1)...]) : rows[..<index].reversed()
    return ahead.first(where: \.isEnabled)?.id ?? selection
  }
}
