import Foundation
import Testing

@testable import Slashie

struct WorkspaceEditorTests {
  @Test func `the subtitle counts launch groups only with two or more`() throws {
    let notes = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let board = Item(
      kind: .tab(TabItem(title: "Board", url: try #require(URL(string: "https://e.com/board")))))
    var workspace = Workspace(
      name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [notes, board])])

    #expect(WorkspaceEditor.subtitle(workspace) == "1 app · 1 tab")

    workspace.groups += [LaunchGroup(name: "Group 2"), LaunchGroup(name: "Group 3")]
    #expect(WorkspaceEditor.subtitle(workspace) == "1 app · 1 tab · 3 launch groups")
  }

  @Test(arguments: [(999.0, 2), (1000.0, 4)])
  func `setting cards go two to a row below 1000 pt`(width: Double, expected: Int) {
    #expect(WorkspaceEditor.settingColumns(width: width) == expected)
  }

  @Test(arguments: [(1, 1400.0, 1), (2, 999.0, 1), (2, 1000.0, 2)])
  func `group cards go two to a row from 1000 pt, and one group fills the row`(
    groups: Int, width: Double, expected: Int
  ) {
    #expect(WorkspaceEditor.groupColumns(groups: groups, width: width) == expected)
  }
}
