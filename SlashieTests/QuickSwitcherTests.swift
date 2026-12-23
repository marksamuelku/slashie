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
  private static func results(_ query: String, _ workspaces: [Workspace]) -> [QuickSwitcher.Row] {
    QuickSwitcher.results(
      for: query, workspaces: workspaces, active: workspaces.first?.id,
      isAccessibilityGranted: true)
  }

  private static func names(_ rows: [QuickSwitcher.Row]) -> [String] {
    rows.map {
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

    #expect(results.map(\.isEnabled) == [true, false, true, true, true, true, true])
    #expect(results[1].disabledReason == "Nothing turned on to open")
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

    let rows = Self.results("acme", [acme])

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

    let row = try #require(results.first)
    #expect(row.id == .command(.focusMode))
    #expect(row.disabledReason == reason)
  }

  /// Acme and Hooli disabled, and Focus Mode without Accessibility.
  private static let movingRows: [QuickSwitcher.Row] = {
    let workspaces = [
      Self.workspace("Acme", enabled: false), Self.workspace("Globex"),
      Self.workspace("Hooli", enabled: false), Self.workspace("Initech"),
    ]
    return QuickSwitcher.results(
      for: "", workspaces: workspaces, active: workspaces[1].id, isAccessibilityGranted: false)
  }()

  private static func id(_ name: String, in rows: [QuickSwitcher.Row]) -> QuickSwitcher.Row.ID {
    rows[Self.names(rows).firstIndex(of: name)!].id
  }

  @Test(arguments: [
    // Onto a dimmed workspace, past a disabled command, and stopping at either end.
    ("Globex", QuickSwitcher.Direction.up, "Acme"),
    ("Acme", .up, "Acme"),
    ("Globex", .down, "Hooli"),
    ("Initech", .down, "New Workspace"),
    ("Capture Current Session", .down, "Open Settings"),
    ("Open Settings", .up, "Capture Current Session"),
    ("Open Slashie Window", .down, "Open Slashie Window"),
  ])
  func `↑↓ move through the list onto dimmed workspaces, skipping disabled commands`(
    from: String, direction: QuickSwitcher.Direction, to: String
  ) {
    let rows = Self.movingRows

    #expect(
      QuickSwitcher.move(Self.id(from, in: rows), direction, in: rows, for: "")
        == Self.id(to, in: rows))
  }

  @Test func `↑↓ skip a disabled launch group`() {
    var acme = Self.workspace("Acme", groups: ["Design", "Email"])
    acme.groups[0].items[0].isEnabled = false
    let rows = Self.results("acme", [acme])

    #expect(
      QuickSwitcher.move(Self.id("Acme", in: rows), .down, in: rows, for: "")
        == Self.id("Acme › Email", in: rows))
    #expect(
      QuickSwitcher.move(Self.id("Acme › Email", in: rows), .up, in: rows, for: "")
        == Self.id("Acme", in: rows))
  }

  @Test func `⌘E acts on the selected workspace row, and on nothing while a command is selected`() {
    let rows = Self.movingRows

    #expect(
      QuickSwitcher.workspaceToEdit(Self.id("Initech", in: rows), in: rows)?.name == "Initech")
    #expect(QuickSwitcher.workspaceToEdit(Self.id("Acme", in: rows), in: rows)?.name == "Acme")
    #expect(QuickSwitcher.workspaceToEdit(.command(.newWorkspace), in: rows) == nil)
    #expect(QuickSwitcher.workspaceToEdit(nil, in: rows) == nil)
  }

  @Test(
    arguments: [
      // Its symbol, its colour, whether its app is on, whether the app's icon stands for it.
      ("briefcase", nil, true, true),
      ("briefcase", nil, false, false),
      ("briefcase", .blue, true, false),
      ("star", nil, true, false),
    ] as [(String, IconColor?, Bool, Bool)])
  func `an app's icon stands for a workspace only until the person picks a symbol or colour`(
    icon: String, color: IconColor?, isEnabled: Bool, showsApp: Bool
  ) {
    var workspace = Self.workspace("Acme", enabled: isEnabled)
    workspace.icon = icon
    workspace.iconColor = color

    #expect((QuickSwitcher.appIcon(for: workspace) != nil) == showsApp)
  }

  @Test(
    arguments: [
      ("Globex", "↩ Open · ⌘E Edit · esc Close"),
      ("Acme", "⌘E Edit · esc Close"),
      ("Acme › Design", "↩ Launch Group · esc Close"),
      ("New Workspace", "↩ Run · esc Close"),
      (nil, "esc Close"),
    ] as [(String?, String)])
  func `the hint names only the keys that work on the selection`(selected: String?, hint: String) {
    var acme = Self.workspace("Acme", groups: ["Design"])
    let design = acme.groups[0]
    acme.groups[0].items[0].isEnabled = false
    let rows: [QuickSwitcher.Row] = [
      .workspace(Self.workspace("Globex")), .workspace(acme), .group(design, in: acme),
      .command(.newWorkspace, disabledReason: nil),
    ]

    #expect(
      QuickSwitcher.hint(
        for: selected.map { name in rows[Self.names(rows).firstIndex(of: name)!] }) == hint)
  }

  @Test
  func `the first selection is the first enabled row, else the first dimmed workspace, or none`() {
    let acme = Self.workspace("Acme", enabled: false)
    let globex = Self.workspace("Globex")

    #expect(
      QuickSwitcher.firstSelection(in: Self.results("", [acme, globex]), for: "")
        == .workspace(globex.id))
    #expect(
      QuickSwitcher.firstSelection(in: Self.results("acm", [acme]), for: "acm")
        == .workspace(acme.id))
    let focusMode = QuickSwitcher.results(
      for: "focus", workspaces: [acme], active: nil, isAccessibilityGranted: true)
    #expect(QuickSwitcher.firstSelection(in: focusMode, for: "focus") == nil)
  }

  @Test(arguments: [
    (["North Studio", "Studio"], "Studio", ["Studio", "North Studio"]),
    (["Studio", "North Studio"], " studio ", ["Studio", "North Studio"]),
    (["Studio West", "Studio"], "studio", ["Studio", "Studio West"]),
    (["Studio", "Studio West"], "studio", ["Studio", "Studio West"]),
    (["Résumé", "Resume"], "resume", ["Resume", "Résumé"]),
    (["Resume", "Résumé"], "RÉSUMÉ", ["Résumé", "Resume"]),
    (["Studio"], "globex", []),
  ])
  func `a full name comes first and is selected, whatever the saved order`(
    saved: [String], query: String, expected: [String]
  ) {
    let rows = Self.results(query, saved.map { Self.workspace($0) })

    #expect(Self.names(rows) == expected)
    #expect(QuickSwitcher.firstSelection(in: rows, for: query) == rows.first?.id)
  }

  @Test func `a full name with nothing on keeps the selection from what else matches`() {
    var acme = Self.workspace("Acme", groups: ["Design", "Email"])
    for group in acme.groups.indices { acme.groups[group].items[0].isEnabled = false }
    let west = Self.workspace("Acme West")
    let rows = Self.results("acme", [west, acme])

    #expect(QuickSwitcher.firstSelection(in: rows, for: "acme") == .workspace(acme.id))
    #expect(QuickSwitcher.workspaceToEdit(.workspace(acme.id), in: rows)?.id == acme.id)
    // Part of the name still goes to the first that opens.
    #expect(
      QuickSwitcher.firstSelection(in: Self.results("acm", [acme, west]), for: "acm")
        == .workspace(west.id))
  }

  @Test func `a selection no longer listed moves to the first selection`() {
    let globex = Self.workspace("Globex")

    #expect(
      QuickSwitcher.move(.workspace(UUID()), .down, in: Self.results("", [globex]), for: "")
        == .workspace(globex.id))
  }
}
