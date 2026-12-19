import Foundation
import Testing

@testable import Slashie

@MainActor struct WhatsNewTests {
  @Test(
    arguments: [
      // A fresh install.
      (nil, false, true, WhatsNew.Launch.record),
      // Quit during onboarding, then updated: Welcome shows alone.
      ("0.1.0", false, true, .record),
      // An upgrade from 0.1.0, which had no lastSeenVersion.
      (nil, true, true, .show),
      ("0.1.0", true, true, .show),
      ("0.2.0", true, true, .nothing),
      ("0.1.0", true, false, .record),
    ] as [(String?, Bool, Bool, WhatsNew.Launch)])
  func `shows once after an update with notes, and records the version without them`(
    lastSeen: String?, onboardingCompleted: Bool, hasNotes: Bool, launch: WhatsNew.Launch
  ) {
    #expect(
      WhatsNew.launch(
        version: "0.2.0", lastSeen: lastSeen, onboardingCompleted: onboardingCompleted,
        hasNotes: hasNotes) == launch)
  }

  @Test func `groups become headings, bullets render inline Markdown, stray lines paragraphs`()
    throws
  {
    let blocks = WhatsNew.blocks(
      """
      Before the groups.
      ### Workspaces
      -  **Faster opening:** apps open in parallel.

        ###   Update Checks  \t
      - Press `⌘K` or read [the guide](https://example.com/guide).
      """)

    #expect(blocks.count == 5)
    #expect(blocks[0] == .paragraph("Before the groups."))
    #expect(blocks[1] == .heading("Workspaces"))
    #expect(blocks[3] == .heading("Update Checks"))
    guard case .bullet(let bold) = blocks[2], case .bullet(let code) = blocks[4] else {
      Issue.record("Not bullets: \(blocks[2]), \(blocks[4])")
      return
    }
    #expect(String(bold.characters) == "Faster opening: apps open in parallel.")
    #expect(bold.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
    #expect(String(code.characters) == "Press ⌘K or read the guide.")
    #expect(code.runs.contains { $0.inlinePresentationIntent == .code })
    #expect(code.runs.contains { $0.link == URL(string: "https://example.com/guide") })
  }

  @Test func `an image line becomes an image, and one without alt text stays a paragraph`() {
    let blocks = WhatsNew.blocks(
      """
      - Bigger tiles.
      ![The main window's tiles](v0.2.0/tiles.png)
      ![](v0.2.0/tiles.png)
      """)

    #expect(
      blocks.dropFirst() == [
        .image(alt: "The main window's tiles", path: "v0.2.0/tiles"),
        .paragraph("![](v0.2.0/tiles.png)"),
      ])
  }

  @Test func `notes holding only whitespace have no blocks`() {
    #expect(WhatsNew.blocks(" \n\n\t\n").isEmpty)
  }

  @Test func `all releases opens the website's entry for the version, and needs a website`() {
    #expect(
      WhatsNew.allReleases(website: "https://example.com/slashie/", version: "0.2.0")
        == URL(string: "https://example.com/slashie/whats-new.html#v0.2.0"))
    #expect(WhatsNew.allReleases(website: nil, version: "0.2.0") == nil)
  }
}
