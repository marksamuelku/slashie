import Foundation
import Testing

@testable import Slashie

struct WorkspaceTests {
  static let acme = Workspace(name: "Acme", icon: "briefcase")
  static let globex = Workspace(name: "Globex", icon: "house")

  @Test(arguments: [
    ("  ", nil, Result<String, Workspace.NameError>.failure(.empty)),
    ("acme", nil, .failure(.duplicate)),
    (" Acme ", globex.id, .failure(.duplicate)),
    ("ACME", acme.id, .success("ACME")),
    (" Initech ", nil, .success("Initech")),
  ])
  func `name validation`(
    name: String, editing: Workspace.ID?, expected: Result<String, Workspace.NameError>
  ) {
    #expect(
      Workspace.validatedName(name, excluding: editing, among: [Self.acme, Self.globex]) == expected
    )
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

  @Test(arguments: [
    ("dup.example.com", "dup.example.com", true),
    ("dup.example.com/", "dup.example.com", true),
    ("dup.example.com", "dup.example.com/", true),
    ("dup.example.com?q=1", "dup.example.com/?q=1", true),
    ("dup.example.com/board", "DUP.example.com/board", true),
    ("dup.example.com/board", "HTTPS://dup.example.com/board", true),
    ("dup.example.com/board", "dup.example.com./board", true),
    ("dup.example.com/board", "http://dup.example.com/board", false),
    ("dup.example.com/board", "dup.example.com/Board", false),
    ("dup.example.com/a", "dup.example.com/a/", false),
    ("dup.example.com", "dup.example.com/a", false),
    ("dup.example.com", "dup.example.com?q=1", false),
    ("dup.example.com", "dup.example.com#x", false),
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

  @Test func `moving tabs leaves apps in place`() throws {
    let app = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let tabs = try (1...3).map {
      Item(
        kind: .tab(TabItem(title: "\($0)", url: try #require(URL(string: "https://e.com/\($0)")))))
    }
    var workspace = Workspace(
      name: "Acme", icon: "briefcase", items: [tabs[0], app, tabs[1], tabs[2]])

    workspace.moveTabs(fromOffsets: [2], toOffset: 0)

    #expect(workspace.items.map(\.id) == [tabs[2].id, app.id, tabs[0].id, tabs[1].id])
  }

  @Test func `a duplicate gets fresh ids and a free name`() {
    let item = Item(
      kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
    let original = Workspace(name: "Acme", icon: "briefcase", items: [item])
    let taken = Workspace(name: "acme copy", icon: "house")

    let copy = original.duplicated(among: [original, taken])

    #expect(copy.name == "Acme copy 2")
    #expect(copy.id != original.id)
    #expect(copy.items.first?.id != item.id)
    #expect(copy.items.first?.kind == item.kind)
  }

  @Test func `a duplicate of a copy numbers the copy`() {
    let original = Workspace(name: "Acme", icon: "briefcase")
    let copy = Workspace(name: "Acme copy", icon: "briefcase")

    #expect(copy.duplicated(among: [original, copy]).name == "Acme copy 2")
  }

  @Test func `a name that only looks like a copy keeps its number`() {
    let budget = Workspace(name: "Budget copy 2024", icon: "briefcase")

    #expect(budget.duplicated(among: [budget]).name == "Budget copy 2024 copy")
  }

  @Test(arguments: [
    (["MASS copy"], "Maß", "Maß copy 2"),
    (["Acme", "Acme copy"], "Acme Copy 9", "Acme copy 2"),
    (["Delta"], "Delta COPY", "Delta copy 2"),
  ])
  func `a duplicate compares names as name validation does`(
    others: [String], name: String, expected: String
  ) {
    let workspace = Workspace(name: name, icon: "briefcase")
    let existing = others.map { Workspace(name: $0, icon: "briefcase") } + [workspace]

    #expect(workspace.duplicated(among: existing).name == expected)
  }
}
