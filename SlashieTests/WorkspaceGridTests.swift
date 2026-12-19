import Foundation
import Testing

@testable import Slashie

struct WorkspaceGridTests {
  @Test(arguments: [(705, 1), (706, 2), (1280, 3)])
  func `the grid fits columns at least 320 pt wide, 18 apart, inside 24 pt edges`(
    width: Double, columns: Int
  ) {
    #expect(WorkspaceGrid.columns(fitting: width) == columns)
  }

  @Test(arguments: [
    (
      BrowserTarget?.some(.chromium(.chrome, profileDirectory: "Profile 1")),
      "Chrome · Client A"
    ),
    (.chromium(.chrome, profileDirectory: "Profile 2"), "Chrome · Profile 2"),
    (.chromium(.edge, profileDirectory: "Default"), "Edge · Default"),
    (.safari, "Safari"),
    (nil, "No browser profile"),
  ])
  func `a tile's summary ends with the browser and profile name`(
    profile: BrowserTarget?, browser: String
  ) {
    var workspace = Workspace(name: "Client A", icon: "briefcase", browserProfile: profile)
    workspace.groups[0].items = [
      Item(kind: .app(AppItem(url: URL(filePath: "/Applications/Mail.app"), name: "Mail"))),
      Item(kind: .tab(TabItem(title: "Docs", url: URL(string: "https://example.com")!))),
      Item(kind: .tab(TabItem(title: "Wiki", url: URL(string: "https://example.org")!))),
    ]
    let browsers = [
      DetectedBrowser(
        browser: .chrome,
        profiles: .success([BrowserProfile(directory: "Profile 1", name: "Client A")])
      )
    ]

    #expect(
      WorkspaceGrid.summary(workspace, browsers: browsers) == "1 app · 2 tabs · \(browser)")
  }

  // 36 pt icons; "+<n>" 13 pt wide ("+1"), 21 pt ("+10") or 23 pt ("+44"), 6 pt after the
  // last icon.
  @Test(arguments: [
    (3, 0.0, 300.0, 3, 6.0),
    (5, 0, 156, 5, 6),
    (5, 0, 152, 5, 7),
    (6, 13, 175, 5, 6),
    (6, 13, 170, 5, 8),
    (6, 13, 132, 5, 17),
    (15, 21, 132, 5, 19),
    (49, 23, 132, 5, 20),
    (49, 23, 128, 4, 15),
    (6, 13, 110, 4, 18),
    (6, 13, 40, 1, 6),
  ])
  func `a tile's icon row shows 5 icons, overlapped only as far as the row needs`(
    apps: Int, countWidth: Double, row: Double, shown: Int, overlap: Double
  ) {
    let icons = WorkspaceGrid.appIcons(
      count: apps, countWidth: { _ in CGFloat(countWidth) }, fitting: CGFloat(row))
    #expect(icons.shown == shown)
    #expect(icons.overlap == CGFloat(overlap))
  }
}
