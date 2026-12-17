import Foundation
import Testing

@testable import Slashie

struct QuickSwitcherTests {
  private static func workspace(_ name: String, enabled: Bool = true) -> Workspace {
    let item = Item(
      isEnabled: enabled,
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    return Workspace(name: name, icon: "briefcase", groups: [LaunchGroup(items: [item])])
  }

  /// A workspace with one group per name, each holding one item.
  private static func workspace(_ name: String, groups: [String]) -> Workspace {
    let item = {
      Item(kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    }
    return Workspace(
      name: name, icon: "briefcase", groups: groups.map { LaunchGroup(name: $0, items: [item()]) })
  }

  /// Every workspace and the commands, with Focus Mode enabled.
  private static func results(_ query: String, _ workspaces: [Workspace]) -> QuickSwitcher.Results {
    QuickSwitcher.results(
      for: query, workspaces: workspaces, active: workspaces.first?.id,
      isAccessibilityGranted: true)
  }

  private static func names(_ results: QuickSwitcher.Results) -> [String] {
    results.rows.map {
      switch $0 {
      case .workspace(let workspace): workspace.name
      case .group(let group, let workspace): "\(workspace.name) › \(group.name)"
      case .command(let command, _): command.name
      }
    }
  }

  private static let commands = [
    "New Workspace", "Capture Current Session", "Focus Mode: Hide Other Workspaces",
    "Open Settings", "Open Slashie Window",
  ]

  @Test func `an empty query lists every workspace in sidebar order, then the commands`() {
    let workspaces = ["Initech", "Acme", "Globex"].map { Self.workspace($0) }

    let results = Self.results("  ", workspaces)

    #expect(Self.names(results) == ["Initech", "Acme", "Globex"] + Self.commands)
  }

  @Test(arguments: [
    // Prefix, then word start, then contains; ties keep sidebar order.
    (
      "ac",
      [
        "Acme", "Acorn", "Big Accounts", "Lilac", "New Workspace",
        "Focus Mode: Hide Other Workspaces",
      ]
    ),
    // Case- and diacritic-insensitive, both ways.
    ("CAFE", ["Café Roma"]),
    ("émile", ["Emile Studio"]),
    ("open s", ["Open Settings", "Open Slashie Window"]),
    ("window", ["Open Slashie Window"]),
    ("zzz", []),
  ])
  func `typing keeps the names that match, ranked within each section`(
    query: String, expected: [String]
  ) {
    let workspaces = ["Lilac", "Big Accounts", "Acme", "Café Roma", "Acorn", "Emile Studio"]
      .map { Self.workspace($0) }

    #expect(Self.names(Self.results(query, workspaces)) == expected)
  }

  @Test func `a workspace with nothing turned on is disabled`() {
    let results = Self.results(
      "", [Self.workspace("Globex"), Self.workspace("Acme", enabled: false)])

    #expect(results.rows.map(\.isEnabled) == [true, false, true, true, true, true, true])
    #expect(results.rows[1].disabledReason == "Nothing turned on to open")
  }

  @Test func `launch groups list only for a query, from workspaces with two or more groups`() {
    let workspaces = [
      Self.workspace("Acme", groups: ["Design", "Email"]),
      Self.workspace("Globex", groups: ["Design"]),
    ]

    #expect(Self.names(Self.results("", workspaces)) == ["Acme", "Globex"] + Self.commands)
    #expect(Self.names(Self.results("design", workspaces)) == ["Acme › Design"])
  }

  @Test(arguments: [
    // On the group's name or its workspace's; prefix before word start before contains, by the
    // better of the two; ties keep sidebar, then group order.
    ("des", ["Acme › Design", "Initech › Design", "Initech › Code Design"]),
    ("acme", ["Acme", "Acme › Design", "Acme › Email"]),
    ("mail", ["Initech › Mail", "Acme › Email"]),
    ("ACMÉ", ["Acme", "Acme › Design", "Acme › Email"]),
  ])
  func `a launch group matches on its own name or its workspace's`(
    query: String, expected: [String]
  ) {
    let workspaces = [
      Self.workspace("Acme", groups: ["Design", "Email"]),
      Self.workspace("Initech", groups: ["Code Design", "Mail", "Design"]),
    ]

    #expect(Self.names(Self.results(query, workspaces)) == expected)
  }

  @Test func `a launch group with nothing turned on is disabled`() {
    var acme = Self.workspace("Acme", groups: ["Design", "Email"])
    acme.groups[1].items[0].isEnabled = false

    let rows = Self.results("acme", [acme]).rows

    #expect(rows.map(\.isEnabled) == [true, true, false])
    #expect(rows[2].disabledReason == "Nothing turned on to open")
  }

  @Test(arguments: [
    // Active workspace (by index; -1 for one since deleted), Accessibility, reason.
    (0 as Int?, true, nil as String?),
    (nil, true, "Open a workspace first"),
    (-1, true, "Open a workspace first"),
    (0, false, "Needs Accessibility"),
    (nil, false, "Open a workspace first"),
  ])
  func `Focus Mode needs an active workspace and Accessibility`(
    active: Int?, isAccessibilityGranted: Bool, reason: String?
  ) throws {
    let workspaces = [Self.workspace("Acme")]

    let results = QuickSwitcher.results(
      for: "focus", workspaces: workspaces,
      active: active.map { $0 < 0 ? UUID() : workspaces[$0].id },
      isAccessibilityGranted: isAccessibilityGranted)

    let row = try #require(results.rows.first)
    #expect(row.id == .command(.focusMode))
    #expect(row.disabledReason == reason)
  }

  /// Acme and Hooli disabled; Focus Mode enabled unless `isAccessibilityGranted` is false.
  private static func movingResults(isAccessibilityGranted: Bool = true) -> QuickSwitcher.Results {
    let workspaces = [
      Self.workspace("Acme", enabled: false), Self.workspace("Globex"),
      Self.workspace("Hooli", enabled: false), Self.workspace("Initech"),
    ]
    return QuickSwitcher.results(
      for: "", workspaces: workspaces, active: workspaces[1].id,
      isAccessibilityGranted: isAccessibilityGranted)
  }

  private static func id(_ name: String, in results: QuickSwitcher.Results) -> QuickSwitcher.Row.ID
  {
    results.rows[Self.names(results).firstIndex(of: name)!].id
  }

  /// Each name's frame: the tiles in a row, then the chips in two wrapped lines.
  private static func frames(in results: QuickSwitcher.Results) -> [QuickSwitcher.Row.ID: CGRect] {
    let layout: [(String, x: CGFloat, y: CGFloat)] = [
      ("Acme", 0, 0), ("Globex", 182, 0), ("Hooli", 364, 0), ("Initech", 546, 0),
      ("New Workspace", 0, 200), ("Capture Current Session", 130, 200),
      ("Focus Mode: Hide Other Workspaces", 460, 200),
      ("Open Settings", 0, 236), ("Open Slashie Window", 130, 236),
    ]
    return Dictionary(
      uniqueKeysWithValues: layout.map { name, x, y in
        (Self.id(name, in: results), CGRect(x: x, y: y, width: 168, height: 28))
      })
  }

  @Test(arguments: [
    // ←→ stay in their row and land on dimmed tiles but skip disabled chips; nothing wraps.
    ("Acme", QuickSwitcher.Direction.left, "Acme"),
    ("Globex", .left, "Acme"),
    ("Globex", .right, "Hooli"),
    ("Initech", .right, "Initech"),
    ("Capture Current Session", .right, "Focus Mode: Hide Other Workspaces"),
    ("Focus Mode: Hide Other Workspaces", .right, "Focus Mode: Hide Other Workspaces"),
    ("Open Slashie Window", .left, "Open Settings"),
    // ↑↓ go to the next row, onto the tile or enabled chip nearest across, and stop at the ends.
    ("Globex", .up, "Globex"),
    ("Hooli", .down, "Focus Mode: Hide Other Workspaces"),
    ("Globex", .down, "Capture Current Session"),
    ("Initech", .down, "Focus Mode: Hide Other Workspaces"),
    ("New Workspace", .up, "Acme"),
    ("Focus Mode: Hide Other Workspaces", .up, "Initech"),
    ("Focus Mode: Hide Other Workspaces", .down, "Open Slashie Window"),
    ("Open Settings", .up, "New Workspace"),
    ("Open Settings", .down, "Open Settings"),
  ])
  func `the selection moves across tiles and chip rows, skipping disabled chips`(
    from: String, direction: QuickSwitcher.Direction, to: String
  ) {
    let results = Self.movingResults()

    #expect(
      QuickSwitcher.move(
        Self.id(from, in: results), direction, in: results, frames: Self.frames(in: results))
        == Self.id(to, in: results))
  }

  @Test(
    arguments: [
      // An empty field, or one with only spaces (`results` trims them), moves the selection.
      (QuickSwitcher.Direction.left, "", nil, true),
      (.right, "", nil, true),
      (.left, " ", 1..<1, true),
      // With text, ←→ move the caret, except past an end with nothing selected.
      (.left, "lab", 1..<1, false),
      (.right, "lab", 1..<1, false),
      (.left, "lab", 0..<0, true),
      (.right, "lab", 3..<3, true),
      (.left, "lab", 0..<3, false),
      (.right, "lab", 0..<3, false),
      (.left, "lab", nil, false),
      // ↑↓ always move the selection.
      (.up, "lab", 1..<1, true),
      (.down, "lab", 1..<1, true),
    ] as [(QuickSwitcher.Direction, String, Range<Int>?, Bool)])
  func `←→ move the caret in a query with text, and the selection past its ends`(
    direction: QuickSwitcher.Direction, query: String, caret: Range<Int>?, movesSelection: Bool
  ) {
    let caret = caret.map {
      query.index(
        query.startIndex, offsetBy: $0.lowerBound)..<query.index(
          query.startIndex, offsetBy: $0.upperBound)
    }

    #expect(
      QuickSwitcher.arrowMovesSelection(
        direction, query: query, caret: caret, hasModifier: false) == movesSelection)
  }

  @Test func `an arrow with a modifier stays a text key at the query's ends`() {
    let query = "acm"
    let start = query.startIndex..<query.startIndex
    let end = query.endIndex..<query.endIndex

    #expect(!QuickSwitcher.arrowMovesSelection(.right, query: query, caret: end, hasModifier: true))
    #expect(
      !QuickSwitcher.arrowMovesSelection(.left, query: query, caret: start, hasModifier: true))
    #expect(QuickSwitcher.arrowMovesSelection(.right, query: "", caret: nil, hasModifier: true))
    #expect(QuickSwitcher.arrowMovesSelection(.down, query: query, caret: end, hasModifier: true))
  }

  @Test func `↑↓ pass over a chip row with nothing enabled`() {
    let results = Self.movingResults(isAccessibilityGranted: false)
    var frames = Self.frames(in: results)
    // Focus Mode, disabled, alone on the first chip row.
    for name in ["New Workspace", "Capture Current Session"] {
      frames[Self.id(name, in: results)]?.origin.y = 236
    }

    #expect(
      QuickSwitcher.move(Self.id("Globex", in: results), .down, in: results, frames: frames)
        == Self.id("Capture Current Session", in: results))
  }

  @Test func `chips not laid out yet move as one row`() {
    let results = Self.movingResults()
    let move = { (from: String, direction: QuickSwitcher.Direction) in
      QuickSwitcher.move(Self.id(from, in: results), direction, in: results, frames: [:])
    }

    #expect(
      move("Focus Mode: Hide Other Workspaces", .right) == Self.id("Open Settings", in: results))
    #expect(move("Open Settings", .down) == Self.id("Open Settings", in: results))
  }

  @Test func `Edit acts on the selected workspace tile, and on nothing while a chip is selected`() {
    let results = Self.movingResults()

    #expect(
      QuickSwitcher.workspaceToEdit(Self.id("Initech", in: results), in: results)?.name
        == "Initech")
    #expect(
      QuickSwitcher.workspaceToEdit(Self.id("Acme", in: results), in: results)?.name == "Acme")
    #expect(QuickSwitcher.workspaceToEdit(.command(.newWorkspace), in: results) == nil)
    #expect(QuickSwitcher.workspaceToEdit(nil, in: results) == nil)
  }

  @Test func `the first selection is the first enabled row, else the first dimmed tile, or none`() {
    let acme = Self.workspace("Acme", enabled: false)
    let globex = Self.workspace("Globex")

    #expect(
      QuickSwitcher.firstSelection(in: Self.results("", [acme, globex]).rows)
        == .workspace(globex.id))
    #expect(
      QuickSwitcher.firstSelection(in: Self.results("acme", [acme]).rows) == .workspace(acme.id))
    let focusMode = QuickSwitcher.results(
      for: "focus", workspaces: [acme], active: nil, isAccessibilityGranted: true)
    #expect(QuickSwitcher.firstSelection(in: focusMode.rows) == nil)
  }

  @Test func `a selection no longer listed moves to the first selection`() {
    let globex = Self.workspace("Globex")

    #expect(
      QuickSwitcher.move(.workspace(UUID()), .right, in: Self.results("", [globex]), frames: [:])
        == .workspace(globex.id))
  }
}
