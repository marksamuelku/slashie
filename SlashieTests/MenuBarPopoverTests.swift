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

extension MenuBarPopoverTests {
  @Test(.timeLimit(.minutes(1))) @MainActor
  func `↩ opens the highlighted workspace on a press, not on a key repeat`() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let hub = Hub(
      store: WorkspaceStore(fileURL: folder.appending(path: "workspaces.json")),
      settings: AppSettings(fileURL: folder.appending(path: "settings.json"), workspaces: []),
      effects: Hub.OpenEffects(
        detectBrowsers: { ([], []) }, launch: { _, _ in }, leaveOthers: { _, _, _, _ in }),
      toastFloats: { _ in false })
    let app = Item(
      kind: .app(
        AppItem(url: URL(filePath: "/System/Applications/Calculator.app"), name: "Calculator")))
    hub.add(Workspace(name: "Studio", icon: "star", groups: [LaunchGroup(items: [app])]))
    var dismissals = 0
    let window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: .titled,
      backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(rootView: MenuBarPopover(hub: hub) { dismissals += 1 })
    window.contentView = host
    window.layoutIfNeeded()
    func field(in view: NSView) -> NSTextField? {
      view as? NSTextField ?? view.subviews.lazy.compactMap(field).first
    }
    window.makeFirstResponder(try #require(field(in: host)))
    let editor = try #require(window.firstResponder as? NSTextView)
    editor.insertText("studio", replacementRange: editor.selectedRange())
    // The highlight follows the text a turn later.
    try await Task.sleep(for: .milliseconds(100))

    window.sendEvent(try returnKeyDown(isRepeat: true))
    #expect(hub.activeWorkspace == nil)
    #expect(dismissals == 0)

    window.sendEvent(try returnKeyDown(isRepeat: false))
    #expect(hub.activeWorkspace == hub.selection)
    #expect(dismissals == 1)
  }

  private func returnKeyDown(isRepeat: Bool) throws -> NSEvent {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: isRepeat,
        keyCode: 36))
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
      PopoverList.actions(of: studio, hasFailures: false) == [
        .group(studio.groups[0].id, in: studio.id), .group(studio.groups[1].id, in: studio.id),
        .edit(studio.id),
      ])
    #expect(PopoverList.actions(of: home, hasFailures: false) == [.edit(home.id)])
  }

  @Test func `the highlight moves through rows and shown actions, and stays at either end`() {
    var list = PopoverList()
    list.toggleActions(of: studio.id)
    #expect(list.highlight == nil)

    var visited: [PopoverList.Entry?] = []
    for _ in 1...7 {
      list.move(.down, in: all, failing: [])
      visited.append(list.highlight)
    }
    #expect(
      visited
        == [.workspace(studio.id)] + PopoverList.actions(of: studio, hasFailures: false)
        + [.workspace(stale.id), .workspace(home.id), .workspace(home.id)])

    for _ in 1...7 { list.move(.up, in: all, failing: []) }
    #expect(list.highlight == .workspace(studio.id))
  }

  @Test func `Review… comes first among a row's actions while something of it failed to open`() {
    var list = PopoverList()
    list.toggleActions(of: home.id)
    let entries = list.entries(in: all, failing: [home.id, studio.id])
    #expect(
      entries == [
        .workspace(studio.id), .workspace(stale.id), .workspace(home.id), .review(home.id),
        .edit(home.id),
      ])
    #expect(!list.entries(in: all, failing: [studio.id]).contains(.review(home.id)))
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

  @Test(arguments: [
    (["North Studio", "Studio"], "Studio", ["Studio", "North Studio"]),
    (["Studio", "North Studio"], " studio ", ["Studio", "North Studio"]),
    (["Studio West", "Studio"], "studio", ["Studio", "Studio West"]),
    (["Studio", "Studio West"], "studio", ["Studio", "Studio West"]),
    (["Résumé", "Resume"], "resume", ["Resume", "Résumé"]),
    (["Resume", "Résumé"], "RÉSUMÉ", ["Résumé", "Resume"]),
    (["Studio"], "globex", []),
  ])
  func `a full name comes first, whatever the saved order`(
    saved: [String], query: String, expected: [String]
  ) {
    let workspaces = saved.map { Self.workspace($0, groups: 1) }
    var list = PopoverList()
    list.query = query
    list.highlightFirstMatch(in: workspaces)

    let matches = list.matches(in: workspaces)
    #expect(matches.map(\.name) == expected)
    #expect(list.highlight == matches.first.map { .workspace($0.id) })
  }

  @Test func `a full name with nothing on keeps the highlight, and the arrows leave it`() {
    let west = Self.workspace("Studio West", groups: 1)
    let off = Self.workspace("Studio", groups: 1, isEnabled: false)
    var list = PopoverList()
    list.query = "studio"
    list.highlightFirstMatch(in: [west, off])
    #expect(list.highlight == .workspace(off.id))

    list.move(.down, in: [west, off], failing: [])
    #expect(list.highlight == .workspace(west.id))
  }

  @Test func `a first match with nothing on gives way to a later one that can open`() {
    var list = PopoverList()
    list.query = "st"
    list.highlightFirstMatch(in: [stale, studio])
    #expect(list.highlight == .workspace(studio.id))
  }

  @Test func `changed text takes the highlight back to the first match, and no text clears it`() {
    var list = searching("o")
    list.move(.down, in: all, failing: [])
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
    for _ in 0..<moves { list.move(.down, in: all, failing: []) }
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
    list.move(.down, in: all, failing: [])
    list.toggleActions(of: home.id)
    #expect(list.expanded == home.id)
    #expect(list.highlight == .workspace(studio.id))
  }
}
