import SwiftUI
import Testing

@testable import Slashie

struct MenuBarPopoverTests {
  @Test(arguments: [
    ("Twenty characters!!!", "Twenty characters!!!"),
    ("Twenty-one characters", "Twenty-one…haracters"),
    ("👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻 Client work", "👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻…ient work"),
  ])
  func `a name past 20 characters is shortened in the middle`(name: String, title: String) {
    #expect(MenuBarLabel.title(name) == title)
  }

  @Test(arguments: [
    (true, false, false, nil),
    (true, true, false, Color.primary.opacity(0.14)),
    (true, true, true, .primary.opacity(0.24)),
    (true, false, true, .primary.opacity(0.24)),
    (false, true, false, nil),
    (false, true, true, nil),
  ])
  func `a row that can open is filled on hover and more while pressed`(
    canOpen: Bool, isHovered: Bool, isPressed: Bool, fill: Color?
  ) {
    #expect(
      PopoverRowStyle.fill(canOpen: canOpen, isHovered: isHovered, isPressed: isPressed) == fill)
  }
}

struct PopoverListTests {
  private let studio = workspace("Studio", groups: 2)
  private let stale = workspace("Stale", groups: 1, isEnabled: false)
  private let home = workspace("Home", groups: 1)
  private var all: [Workspace] { [studio, stale, home] }

  private static func workspace(_ name: String, groups: Int, isEnabled: Bool = true) -> Workspace {
    let tab = Item(
      isEnabled: isEnabled,
      kind: .tab(TabItem(title: "Page", url: URL(string: "https://example.com")!)))
    return Workspace(
      name: name, icon: "star",
      groups: (1...groups).map { LaunchGroup(name: "Group \($0)", items: [tab]) })
  }

  private func searching(_ query: String) -> PopoverList {
    var list = PopoverList()
    list.query = query
    list.highlightFirstMatch(in: all)
    return list
  }

  @Test func `a row's actions are its groups, when it has several, then Edit Workspace`() {
    #expect(
      PopoverList.actions(of: studio) == [
        .group(studio.groups[0].id, in: studio.id), .group(studio.groups[1].id, in: studio.id),
        .edit(studio.id),
      ])
    #expect(PopoverList.actions(of: home) == [.edit(home.id)])
  }

  @Test func `the highlight moves through rows and shown actions, and stays at either end`() {
    var list = PopoverList()
    list.toggleActions(of: studio.id)
    #expect(list.highlight == nil)

    var visited: [PopoverList.Entry?] = []
    for _ in 1...7 {
      list.move(.down, in: all)
      visited.append(list.highlight)
    }
    #expect(
      visited
        == [.workspace(studio.id)] + PopoverList.actions(of: studio)
        + [.workspace(stale.id), .workspace(home.id), .workspace(home.id)])

    for _ in 1...7 { list.move(.up, in: all) }
    #expect(list.highlight == .workspace(studio.id))
  }

  @Test(arguments: [
    ("", nil), ("  ", nil), ("st", "Studio"), ("o", "Studio"), ("stal", "Stale"), ("zzz", nil),
  ])
  func `text highlights the first match that can open, else the first match`(
    query: String, name: String?
  ) {
    let highlight = searching(query).highlight
    #expect(all.first { .workspace($0.id) == highlight }?.name == name)
  }

  @Test func `a first match with nothing on gives way to a later one that can open`() {
    var list = PopoverList()
    list.query = "st"
    list.highlightFirstMatch(in: [stale, studio])
    #expect(list.highlight == .workspace(studio.id))
  }

  @Test func `changed text takes the highlight back to the first match, and no text clears it`() {
    var list = searching("o")
    list.move(.down, in: all)
    #expect(list.highlight == .workspace(home.id))
    list.query = "ho"
    list.highlightFirstMatch(in: all)
    #expect(list.highlight == .workspace(home.id))
    list.query = "o"
    list.highlightFirstMatch(in: all)
    #expect(list.highlight == .workspace(studio.id))
    list.query = ""
    list.highlightFirstMatch(in: all)
    #expect(list.highlight == nil)
  }

  @Test func `→ shows the highlighted row's actions only with the caret at the end`() {
    var list = searching("stal")
    // A press in the middle of the text, one at its end, and one more with the actions shown.
    let handled = [false, true, true].map { list.showActions(isCaretAtEnd: $0) }
    #expect(handled == [false, true, false])
    #expect(list.expanded == stale.id)
  }

  @Test(arguments: [0, 2])
  func `← hides the actions from the row and from an action, and highlights the row`(moves: Int) {
    var list = searching("studio")
    let whileCollapsed = list.hideActions()
    #expect(!whileCollapsed)
    _ = list.showActions(isCaretAtEnd: true)
    for _ in 0..<moves { list.move(.down, in: all) }
    let whileExpanded = list.hideActions()
    #expect(whileExpanded)
    #expect(list.expanded == nil)
    #expect(list.highlight == .workspace(studio.id))
  }

  @Test func `← is the caret's while another row is highlighted`() {
    var list = searching("home")
    list.toggleActions(of: studio.id)
    let isHandled = list.hideActions()
    #expect(!isHandled)
    #expect(list.expanded == studio.id)
  }

  @Test func `one row is expanded at a time, and a hidden action's highlight goes to its row`() {
    var list = searching("studio")
    _ = list.showActions(isCaretAtEnd: true)
    list.move(.down, in: all)
    list.toggleActions(of: home.id)
    #expect(list.expanded == home.id)
    #expect(list.highlight == .workspace(studio.id))
  }
}
