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

  private static func names(_ results: QuickSwitcher.Results) -> [String] {
    results.rows.map {
      switch $0 {
      case .workspace(let workspace): workspace.name
      case .command(let command): command.name
      }
    }
  }

  @Test func `an empty query lists every workspace in sidebar order, then the commands`() {
    let workspaces = ["Initech", "Acme", "Globex"].map { Self.workspace($0) }

    let results = QuickSwitcher.results(for: "  ", workspaces: workspaces)

    #expect(
      Self.names(results)
        == ["Initech", "Acme", "Globex", "New Workspace", "Open Settings", "Open Slashie Window"])
  }

  @Test(arguments: [
    // Prefix, then word start, then contains; ties keep sidebar order.
    ("ac", ["Acme", "Acorn", "Big Accounts", "Lilac", "New Workspace"]),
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

    #expect(Self.names(QuickSwitcher.results(for: query, workspaces: workspaces)) == expected)
  }

  @Test func `a workspace with nothing turned on is disabled; commands never are`() {
    let results = QuickSwitcher.results(
      for: "", workspaces: [Self.workspace("Acme", enabled: false), Self.workspace("Globex")])

    #expect(results.rows.map(\.isEnabled) == [false, true, true, true, true])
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
    let results = QuickSwitcher.results(
      for: "",
      workspaces: [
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
      QuickSwitcher.firstSelection(
        in: QuickSwitcher.results(for: "", workspaces: [acme, globex]).rows)
        == .workspace(globex.id))
    #expect(
      QuickSwitcher.firstSelection(in: QuickSwitcher.results(for: "acme", workspaces: [acme]).rows)
        == nil)
  }

  @Test func `a selection no longer listed moves to the first enabled row`() {
    let globex = Self.workspace("Globex")
    let rows = QuickSwitcher.results(for: "", workspaces: [globex]).rows

    #expect(QuickSwitcher.move(.workspace(UUID()), by: 1, in: rows) == .workspace(globex.id))
  }
}
