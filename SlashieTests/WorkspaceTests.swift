import Foundation
import Testing

@testable import Slashie

struct WorkspaceTests {
  @Test(
    arguments: [
      (true, nil, true), (false, nil, false), (true, .safari, false),
    ] as [(Bool, BrowserTarget?, Bool)])
  func `a workspace needs a browser profile only for tabs that are on`(
    isEnabled: Bool, profile: BrowserTarget?, needsProfile: Bool
  ) {
    let tab = Item(
      isEnabled: isEnabled,
      kind: .tab(TabItem(title: "Board", url: URL(string: "https://example.com/board")!)))
    let workspace = Workspace(
      name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [tab])], browserProfile: profile)
    #expect(workspace.needsBrowserProfile == needsProfile)
  }

  static let acme = Workspace(name: "Acme", icon: "briefcase")
  static let globex = Workspace(name: "Globex", icon: "house")

  @Test(arguments: [
    ("  ", nil, Result<String, Workspace.NameError>.failure(.empty)),
    ("acme", nil, .failure(.duplicate)),
    (" Acme ", globex.id, .failure(.duplicate)),
    ("ACME", acme.id, .success("ACME")),
    (" Initech ", nil, .success("Initech")),
    ("שלום\u{2029}עולם 9", nil, .success("שלום עולם 9")),
    ("Init \u{2028}\r\n\u{0085} ech", nil, .success("Init ech")),
    ("\u{2068} \u{2069}", nil, .failure(.empty)),
    ("\u{200B}\n\u{7}", nil, .failure(.empty)),
    ("\u{2068}Initech\u{2069}", nil, .success("\u{2068}Initech\u{2069}")),
    ("\u{FFF9}\u{2800}", nil, .failure(.empty)),
    ("\u{0600}", nil, .success("\u{0600}")),
  ])
  func `name validation`(
    name: String, editing: Workspace.ID?, expected: Result<String, Workspace.NameError>
  ) {
    #expect(
      Workspace.validatedName(name, excluding: editing, among: [Self.acme, Self.globex]) == expected
    )
  }

  @Test func `a name saved with a line break still clashes on one line`() {
    let saved = Workspace(name: "Foo\nBar", icon: "house")
    #expect(
      Workspace.validatedName("foo bar", excluding: nil, among: [saved]) == .failure(.duplicate))
  }

  @Test(arguments: [
    ("example.com/board", "https://example.com/board"),
    (" http://example.com ", "http://example.com"),
    ("\nexample.com/board\n", "https://example.com/board"),
    ("example.com/\nboard", nil),
    ("example.com/a b", nil),
    ("example.com/a\u{200B}b", nil),
    ("example.com/a\u{7}b", nil),
    ("not a url", nil),
    ("ftp://example.com", nil),
    ("https://", nil),
    ("mailto:a@b.com", nil),
    ("tel:5551234", nil),
    ("localhost:4100/board", "https://localhost:4100/board"),
    (".", nil),
    ("example..com", nil),
    ("-.-", nil),
    ("1.2", nil),
    ("192.168.0.1/admin", "https://192.168.0.1/admin"),
    ("bücher.de", "https://xn--bcher-kva.de"),
    ("ノート・a－b。jp", "https://xn--a-b-um4b3a5yf.jp"),
    ("l·l.cat", "https://xn--ll-0ea.cat"),
    ("☃.net", "https://xn--n3h.net"),
    ("http://[::1]:8080/", "http://[::1]:8080/"),
    ("http://[::g]/", nil),
    ("http://[example.com]/", nil),
    ("http://[1.2.3.4]/", nil),
    ("example.com.", "https://example.com."),
    ("LOCALHOST:4100", "https://LOCALHOST:4100"),
    ("localhost.", "https://localhost."),
    ("999.1.1.1", nil),
    ("example.com:99999", nil),
    ("http://user:pw@example.com", nil),
    ("example.com/?next=http://[::1]/", "https://example.com/?next=http://%5B::1%5D/"),
    ("https://example.com/?next=http://[::1]/", "https://example.com/?next=http://%5B::1%5D/"),
    ("example.com/?q=a|b&x=%20", "https://example.com/?q=a%7Cb&x=%20"),
    ("example.com/?q=100%|%20", "https://example.com/?q=100%25%7C%20"),
    ("example.com/#a#b%20|", "https://example.com/#a%23b%20%7C"),
    ("\u{301}example.com", nil),
    ("example.com/a#\u{301}b#c", "https://example.com/a#%CC%81b%23c"),
    ("example.com:", nil),
    ("example.com:99999999999999999999999", nil),
    ("bücher.de:8080", "https://xn--bcher-kva.de:8080"),
    ("http://wiki:8080/", "http://wiki:8080/"),
    ("wiki", nil),
  ])
  func `tab URL validation`(text: String, expected: String?) {
    #expect(TabItem.validatedURL(text)?.absoluteString == expected)
  }

  @Test(arguments: [
    "\u{2044}", "\u{2215}", "\u{29F5}", "\u{A789}", "\u{2F03}", "㎧", "⅟", "🙼", "⧶", "‰",
  ])
  func `a web address with a lookalike delimiter is refused only in its host`(lookalike: String) {
    #expect(TabItem.validatedURL("example.com\(lookalike).evil.com") == nil)
    #expect(TabItem.validatedURL("https://example.com\(lookalike).evil.com") == nil)
    for rest in ["/a\(lookalike)b", "?a\(lookalike)b", "#a\(lookalike)b"] {
      #expect(TabItem.validatedURL("example.com\(rest)") != nil)
    }
  }

  @Test(arguments: [
    "h\u{3164}f", "h\u{FE0F}f", "h\u{34F}f", "h\u{2800}f", "h\u{115F}f", "h\u{1160}f", "h\u{FFA0}f",
    "h\u{FFFC}f", "h\u{E0100}f", "h\u{200C}f", "h\u{200D}f", "1\u{FE0F}f", "👍\u{200D}f",
    "🍎\u{200D}🍎", "🇫\u{200D}🇮", "\u{26F9}\u{200D}\u{2642}",
    "👍\u{E0067}\u{E007F}", "🏴\u{E0061}\u{E007F}", "می\u{200C}", "د\u{200C}ر", "ا\u{200C}f",
    "ݙ\u{200C}ر", "ب\u{34F}\u{200C}ه", "ب👍\u{200C}ه", "ب\u{200C}👍ه", "و\u{200C}ىص", "մ\u{200C}կ",
    "ヷ\u{200C}ツ", "ܐ\u{200C}ܐ", "ܕ\u{200C}ܐ", "و\u{200C}آ", "آ\u{200C}ک", "ߺ\u{200C}ߪ",
  ])
  func `a web address with an invisible character inside it is refused`(path: String) {
    #expect(TabItem.validatedURL("example.com/\(path)") == nil)
  }

  @Test(arguments: [
    "👨‍👩‍👧", "1️⃣", "🇫🇮", "👩🏽‍💻", "🏳️‍🌈", "🏴\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}",
    "می\u{200C}خواهم", "क्\u{200C}ष",
  ])
  func `a web address keeps the joiners of an emoji or a word`(path: String) throws {
    let url = try #require(TabItem.validatedURL("example.com/\(path)"))
    #expect(url.path(percentEncoded: false) == "/\(path)")
  }

  @Test(arguments: [
    ("\nBoard\r\n", "Board"),
    ("example.com/\nboard", "example.com/ board"),
    ("Sprint\n\nboard", "Sprint board"),
    ("Sprint \t\n \n board", "Sprint board"),
    ("Sprint\u{00A0}\n\u{3000}board", "Sprint board"),
    ("a \u{0301}\nb", "a \u{0301} b"),
    (" \n\t ", "example.com/board"),
  ])
  func `tab title is one trimmed line, or the site's address`(text: String, expected: String)
    throws
  {
    let url = try #require(TabItem.validatedURL("example.com/board"))
    #expect(TabItem.validatedTitle(text, for: url) == expected)
  }

  @Test func `blank tab title drops an http scheme`() throws {
    let url = try #require(TabItem.validatedURL("http://example.com"))
    #expect(TabItem.validatedTitle("", for: url) == "example.com")
  }

  @Test(arguments: [
    ("example.com/?x=%20", "example.com/?x="),
    ("example.com/?q=a|b&x=%20", "example.com/?q=a|b&x="),
    ("example.com/?x=a%20b", "example.com/?x=a b"),
  ])
  func `blank tab title is the address trimmed`(address: String, expected: String) throws {
    let url = try #require(TabItem.validatedURL(address))
    #expect(TabItem.validatedTitle("", for: url) == expected)
  }

  @Test(arguments: [
    ("dup.example.com", "dup.example.com", true),
    ("dup.example.com/", "dup.example.com", true),
    ("dup.example.com", "dup.example.com/", true),
    ("dup.example.com?q=1", "dup.example.com/?q=1", true),
    ("dup.example.com/board", "DUP.example.com/board", true),
    ("dup.example.com/board", "HTTPS://dup.example.com/board", true),
    ("dup.example.com/board", "dup.example.com./board", true),
    ("dup.example.com/?q=a%7Cb&x=%20", "dup.example.com/?q=a%7cb&x=%20", true),
    ("dup.example.com/a%2fb#%7C", "dup.example.com/a%2Fb#%7c", true),
    ("dup.example.com/board", "http://dup.example.com/board", false),
    ("dup.example.com/board", "dup.example.com/Board", false),
    ("dup.example.com/a", "dup.example.com/a/", false),
    ("dup.example.com", "dup.example.com/a", false),
    ("dup.example.com", "dup.example.com?q=1", false),
    ("dup.example.com", "dup.example.com#x", false),
    ("dup.example.com", "dup.example.com/p%aB", false),
    ("dup.example.com/p%aB", "dup.example.com/q%aB", false),
  ])
  func `adding a web URL skips the same page and returns the listed one`(
    listed: String, added: String, isSamePage: Bool
  ) throws {
    let listedURL = try #require(TabItem.validatedURL(listed))
    var app = AppItem(
      url: URL(filePath: "/Applications/Notes.app"), name: "Notes", opens: [listedURL])

    let alreadyListed = app.addWebURL(try #require(TabItem.validatedURL(added)))

    #expect(alreadyListed == (isSamePage ? listedURL : nil))
    #expect(app.opens.count == (isSamePage ? 1 : 2))
  }

  @Test(arguments: [
    (["/b/", "/a.txt"], ["/a.txt", "/b/"], "/a.txt"),
    (["/a.txt", "/c.txt", "/d/"], ["/a.txt", "/b/", "/c.txt", "/d/"], nil),
  ])
  func `adding files appends the new ones and returns the last listed one only when none was new`(
    picked: [String], opens: [String], selected: String?
  ) {
    var app = AppItem(
      url: URL(filePath: "/Applications/Notes.app"), name: "Notes",
      opens: [URL(filePath: "/a.txt"), URL(filePath: "/b/")])

    let alreadyListed = app.addFiles(picked.map { URL(filePath: $0) })

    #expect(alreadyListed == selected.map { URL(filePath: $0) })
    #expect(app.opens == opens.map { URL(filePath: $0) })
  }

  @Test func `moving tabs leaves apps in place`() {
    let app = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let tabs = Self.tabs("1", "2", "3")
    var group = LaunchGroup(items: [tabs[0], app, tabs[1], tabs[2]])

    group.moveTabs(fromOffsets: [2], toOffset: 0)

    #expect(group.items.map(\.id) == [tabs[2].id, app.id, tabs[0].id, tabs[1].id])
  }

  @Test func `moving an item up or down swaps it with the next one of its kind`() {
    let apps = Self.items("Notes", "Mail")
    let tabs = Self.tabs("1", "2")
    var group = LaunchGroup(items: [apps[0], tabs[0], apps[1], tabs[1]])

    group.moveItem(apps[1].id, by: -1)
    #expect(group.items.map(\.id) == [apps[1].id, tabs[0].id, apps[0].id, tabs[1].id])

    group.moveItem(tabs[0].id, by: 1)
    #expect(group.items.map(\.id) == [apps[1].id, tabs[1].id, apps[0].id, tabs[0].id])

    // Past either end of its kind nothing moves.
    group.moveItem(apps[1].id, by: -1)
    group.moveItem(tabs[0].id, by: 1)
    #expect(group.items.map(\.id) == [apps[1].id, tabs[1].id, apps[0].id, tabs[0].id])
  }

  @Test func `a tab dropped on a tab of its group takes that tab's place`() {
    let tabs = Self.tabs("1", "2", "3")
    var workspace = Workspace(
      name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: tabs)])

    workspace.dropItem(tabs[0].id, onTab: tabs[2].id)
    #expect(workspace.groups[0].items.map(\.id) == [tabs[1].id, tabs[2].id, tabs[0].id])

    workspace.dropItem(tabs[0].id, onTab: tabs[1].id)
    #expect(workspace.groups[0].items.map(\.id) == [tabs[0].id, tabs[1].id, tabs[2].id])
  }

  @Test func `an item dropped on a tab of another group goes to the end of that group`() {
    let tab = Self.tabs("Board")[0]
    let (main, morning) = (Self.items("Notes"), Self.items("Slack"))
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [LaunchGroup(items: main), LaunchGroup(name: "Morning", items: [tab] + morning)])

    workspace.dropItem(main[0].id, onTab: tab.id)

    #expect(workspace.groups[0].items.isEmpty)
    #expect(workspace.groups[1].items == [tab] + morning + main)
  }

  static func items(_ names: String...) -> [Item] {
    names.map {
      Item(kind: .app(AppItem(url: URL(filePath: "/Applications/\($0).app"), name: $0)))
    }
  }

  static func tabs(_ titles: String...) -> [Item] {
    titles.map {
      Item(kind: .tab(TabItem(title: $0, url: URL(string: "https://e.com/\($0)")!)))
    }
  }

  @Test func `deleting a group moves its items to the end of the group above`() {
    let (main, morning) = (Self.items("Notes", "Mail"), Self.items("Slack"))
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [
        LaunchGroup(items: main), LaunchGroup(name: "Morning", items: morning),
        LaunchGroup(name: "Late"),
      ])

    workspace.deleteGroup(workspace.groups[1].id)

    #expect(workspace.groups.map(\.name) == ["Main", "Late"])
    #expect(workspace.groups[0].items == main + morning)
  }

  @Test func `deleting the first group moves its items to the start of the group below`() {
    let (main, morning) = (Self.items("Notes"), Self.items("Slack", "Mail"))
    let display = TargetDisplay(id: UUID(), name: "Studio Display")
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [
        LaunchGroup(items: main),
        LaunchGroup(name: "Morning", display: display, items: morning),
      ])

    #expect(workspace.heir(of: workspace.groups[0].id)?.name == "Morning")
    workspace.deleteGroup(workspace.groups[0].id)

    #expect(workspace.groups.map(\.name) == ["Morning"])
    #expect(workspace.groups[0].items == main + morning)
    // The one group left has no header to show or change its target.
    #expect(workspace.groups[0].display == nil)
  }

  @Test func `a new group takes the first number no group uses`() {
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [LaunchGroup(), LaunchGroup(name: "Group 3")])

    let id = workspace.addGroup()

    #expect(workspace.groups.last?.id == id)
    #expect(workspace.groups.last?.name == "Group 2")
    #expect(workspace.nextGroupName == "Group 4")
  }

  @Test func `a renamed group is trimmed, and an empty name takes the first free number`() {
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [LaunchGroup(), LaunchGroup(name: "Group 2"), LaunchGroup(name: "Group 4")])

    workspace.renameGroup(workspace.groups[0].id, to: " Morning\nOps ")
    workspace.renameGroup(workspace.groups[1].id, to: " \u{200B}\n")

    #expect(workspace.groups.map(\.name) == ["Morning Ops", "Group 2", "Group 4"])
  }

  @Test func `moving an item to another group puts it at the end`() {
    let (main, morning) = (Self.items("Notes", "Mail"), Self.items("Slack"))
    var workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [LaunchGroup(items: main), LaunchGroup(name: "Morning", items: morning)])

    workspace.moveItem(main[0].id, to: workspace.groups[1].id)
    workspace.moveItem(main[1].id, to: workspace.groups[0].id)

    #expect(workspace.groups[0].items == [main[1]])
    #expect(workspace.groups[1].items == morning + [main[0]])
  }

  @Test func `a duplicate gets fresh ids and a free name`() {
    let notes = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let board = Self.tabs("Board")[0]
    let studio = TargetDisplay(id: UUID(), name: "Studio Display")
    let original = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [
        LaunchGroup(items: [notes, board]),
        LaunchGroup(name: "Morning", display: studio, items: [board]),
      ])
    let taken = Workspace(name: "acme copy", icon: "house")

    let copy = original.duplicated(among: [original, taken])

    #expect(copy.name == "Acme copy 2")
    #expect(copy.id != original.id)
    #expect(copy.groups.map(\.name) == ["Main", "Morning"])
    #expect(copy.groups.map(\.display) == [nil, studio])
    #expect(Set(copy.groups.map(\.id)).isDisjoint(with: original.groups.map(\.id)))
    #expect(copy.items.map(\.kind) == original.items.map(\.kind))
    #expect(Set(copy.items.map(\.id)).isDisjoint(with: original.items.map(\.id)))
  }

  @Test func `a duplicate keeps the switch behavior and the icon colour`() {
    let original = Workspace(
      name: "Acme", icon: "briefcase", iconColor: .orange, switchBehavior: .quit)

    let copy = original.duplicated(among: [original])

    #expect(copy.switchBehavior == .quit)
    #expect(copy.iconColor == .orange)
  }

  @Test(arguments: [
    (#", "switchBehavior": "hide""#, SwitchBehavior.hide), ("", nil),
    (#", "switchBehavior": "minimize""#, nil),
  ])
  func `a switch behavior saves and loads, and a missing or unknown one is Default`(
    saved: String, expected: SwitchBehavior?
  ) throws {
    let workspace = try JSONDecoder().decode(
      Workspace.self,
      from: Data(
        #"{"id": "\#(UUID())", "name": "Acme", "icon": "briefcase", "groups": []\#(saved)}"#.utf8))

    #expect(workspace.switchBehavior == expected)
    #expect(
      try JSONDecoder().decode(Workspace.self, from: JSONEncoder().encode(workspace))
        .switchBehavior == expected)
  }

  @Test(arguments: [
    (["MASS copy"], "Maß", "Maß copy 2"),
    (["Acme", "Acme copy"], "Acme Copy 9", "Acme copy 2"),
    (["Delta"], "Delta COPY", "Delta copy 2"),
    (["Acme"], "Acme copy", "Acme copy 2"),
    (["Acme", "Acme copy 2"], "Acme copy", "Acme copy 3"),
    ([], "Budget copy 2024", "Budget copy 2024 copy"),
  ])
  func `a duplicate numbers a name only inside its copy series, compared as name validation does`(
    others: [String], name: String, expected: String
  ) {
    let workspace = Workspace(name: name, icon: "briefcase")
    let existing = others.map { Workspace(name: $0, icon: "briefcase") } + [workspace]

    #expect(workspace.duplicated(among: existing).name == expected)
  }

  @Test func `apps and tabs list every group's, in group order`() {
    let notes = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let slack = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Slack.app"), name: "Slack")))
    let tabs = Self.tabs("1", "2")
    let workspace = Workspace(
      name: "Acme", icon: "briefcase",
      groups: [
        LaunchGroup(items: [tabs[0], notes]),
        LaunchGroup(name: "Morning", items: [slack, tabs[1]]),
      ])

    #expect(workspace.apps.map(\.item.id) == [notes.id, slack.id])
    #expect(workspace.tabs.map(\.item.id) == tabs.map(\.id))
  }

  @Test(
    arguments: [
      (
        .chromium(.chrome, profileDirectory: "Profile 2"),
        ["browser": "com.google.Chrome", "profileDirectory": "Profile 2"]
      ),
      (.safari, ["browser": "com.apple.Safari"]),
    ] as [(BrowserTarget, [String: String])])
  func `a browser profile is saved by bundle id, Safari's without a directory`(
    profile: BrowserTarget, expected: [String: String]
  ) throws {
    let workspace = Workspace(name: "Acme", icon: "briefcase", browserProfile: profile)
    let saved = try #require(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(workspace)) as? [String: Any])

    #expect(saved["browserProfile"] as? [String: String] == expected)
  }

  @Test func `an empty groups list loads as one empty Main group`() throws {
    let workspace = try JSONDecoder().decode(
      Workspace.self,
      from: Data(
        #"{"id": "\#(UUID())", "name": "Acme", "icon": "briefcase", "groups": []}"#.utf8))

    #expect(workspace.groups.map(\.name) == ["Main"])
    #expect(workspace.items.isEmpty)
  }

  @Test func `a group whose display can't be read keeps its items and loses only its target`()
    throws
  {
    let item = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let saved = String(decoding: try JSONEncoder().encode(item), as: UTF8.self)

    let workspace = try JSONDecoder().decode(
      Workspace.self,
      from: Data(
        #"{"id": "\#(UUID())", "name": "Acme", "icon": "briefcase", "groups": [{"id": "\#(UUID())", "name": "Morning", "display": {"id": "not a uuid"}, "items": [\#(saved)]}]}"#
          .utf8))

    #expect(workspace.groups.map(\.name) == ["Morning"])
    #expect(workspace.groups.first?.display == nil)
    #expect(workspace.items == [item])
  }

  @Test(arguments: [
    ("", nil),
    (
      #", "frame": {"display": {"id": "37D8832A-2D66-02CA-B9F7-8F30A301B230", "name": "Studio Display"}, "displaySize": {"width": 2560, "height": 1440}, "x": 1280, "y": 25, "width": 1280, "height": 1390}"#,
      WindowFrame(
        display: TargetDisplay(
          id: UUID(uuidString: "37D8832A-2D66-02CA-B9F7-8F30A301B230")!, name: "Studio Display"),
        displaySize: .init(width: 2560, height: 1440), x: 1280, y: 25, width: 1280, height: 1390)
    ),
    (#", "frame": {"x": "left"}"#, nil),
  ])
  func `an app's frame loads, and one that can't be read is dropped with the item kept`(
    frame: String, expected: WindowFrame?
  ) throws {
    let item = try JSONDecoder().decode(
      Item.self,
      from: Data(
        #"{"id": "\#(UUID())", "isEnabled": true, "kind": {"type": "app", "app": {"url": "file:///Applications/Slack.app/", "name": "Slack", "opens": [], "note": ""\#(frame)}}}"#
          .utf8))

    guard case .app(let app) = item.kind else {
      Issue.record("not an app")
      return
    }
    #expect(app.name == "Slack")
    #expect(app.frame == expected)
  }
}
