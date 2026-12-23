import Foundation
import Testing

@testable import Slashie

struct WorkspaceLinkTests {
  @Test(
    arguments: [
      ("slashie://open/Acme%20Co", "Acme Co"),
      ("slashie://open/R%C3%A9sum%C3%A9", "Résumé"),
      ("slashie://open/Ops%2FInfra", "Ops/Infra"),
      ("slashie://open/%20Acme%0A%20Co%20", "Acme Co"),
      ("slashie://open/", nil),
      ("slashie://edit/Acme", nil),
    ] as [(String, String?)])
  func `an open link gives the whole decoded name; any other link none`(
    link: String, name: String?
  ) throws {
    #expect(WorkspaceLink.name(in: try #require(URL(string: link))) == name)
  }

  @Test(
    arguments: [
      ("acme", "Acme"),
      ("resume", "Resume"),
      ("Résumé", "Résumé"),
      ("RÉSUMÉ", "Résumé"),
      ("Ácme", "Acme"),
      ("old name", "Old\nName"),
      ("Öld name", "Old\nName"),
      ("Globex", nil),
    ] as [(String, String?)])
  func `a name matches ignoring case, diacritics and line breaks, one with its diacritics first`(
    query: String, matched: String?
  ) {
    let workspaces = ["Acme", "Resume", "Résumé", "Old\nName"].map {
      Workspace(name: $0, icon: "briefcase")
    }

    #expect(WorkspaceLink.workspace(named: query, among: workspaces)?.name == matched)
  }

  @Test(arguments: [
    (["North Studio", "Studio"], "Studio"),
    (["Studio", "North Studio"], "Studio"),
    (["Studio West", "Studio"], "Studio"),
    (["Studio", "Studio West"], "Studio"),
    (["Studio West", "North Studio"], nil),
  ])
  func `a link opens only a full name, whatever the saved order`(saved: [String], matched: String?)
  {
    let workspaces = saved.map { Workspace(name: $0, icon: "briefcase") }

    #expect(WorkspaceLink.workspace(named: "studio", among: workspaces)?.name == matched)
  }
}
