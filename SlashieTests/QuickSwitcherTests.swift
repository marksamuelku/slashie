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

  @Test(arguments: [
    // From, step, to. Acme and Hooli are disabled.
    ("Globex", -1, "Globex"),
    ("Globex", 1, "Initech"),
    ("Initech", 1, "New Workspace"),
    ("New Workspace", -1, "Initech"),
    ("Open Slashie Window", 1, "Open Slashie Window"),
  ])
  func `the selection skips disabled rows and stops at the ends`(
    from: String, step: Int, to: String
  ) throws {
    let results = Self.results(
      "",
      [
        Self.workspace("Acme", enabled: false), Self.workspace("Globex"),
        Self.workspace("Hooli", enabled: false), Self.workspace("Initech"),
      ])
    let id = { (name: String) in
      results.rows[Self.names(results).firstIndex(of: name)!].id
    }

    #expect(QuickSwitcher.move(id(from), by: step, in: results.rows) == id(to))
  }

  @Test func `the first selection is the first enabled row, or none`() {
    let acme = Self.workspace("Acme", enabled: false)
    let globex = Self.workspace("Globex")

    #expect(
      QuickSwitcher.firstSelection(in: Self.results("", [acme, globex]).rows)
        == .workspace(globex.id))
    #expect(QuickSwitcher.firstSelection(in: Self.results("acme", [acme]).rows) == nil)
  }

  @Test func `a selection no longer listed moves to the first enabled row`() {
    let globex = Self.workspace("Globex")
    let rows = Self.results("", [globex]).rows

    #expect(QuickSwitcher.move(.workspace(UUID()), by: 1, in: rows) == .workspace(globex.id))
  }
}
