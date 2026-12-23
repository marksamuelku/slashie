import SwiftUI
import Testing

@testable import Slashie

struct WorkspaceGridTests {
  @Test(.timeLimit(.minutes(1))) @MainActor
  func `↩ opens the selected workspace on a press, not on a key repeat`() async throws {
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
    hub.add(Workspace(name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [app])]))
    let window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 800, height: 600), styleMask: .titled,
      backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: WorkspaceGrid(hub: hub))
    window.layoutIfNeeded()
    // The grid takes the focus a turn after it appears.
    while window.firstResponder === window { try await Task.sleep(for: .milliseconds(10)) }

    window.sendEvent(try returnKeyDown(isRepeat: true))
    #expect(hub.activeWorkspace == nil)

    window.sendEvent(try returnKeyDown(isRepeat: false))
    #expect(hub.activeWorkspace == hub.selection)
  }

  private func returnKeyDown(isRepeat: Bool) throws -> NSEvent {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: isRepeat,
        keyCode: 36))
  }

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

  // Chips 60, 80 and 70 pt wide, 6 apart, with a 30 pt "+<n>" chip.
  @Test(arguments: [
    ([60.0], 500.0, 0, 0),
    ([60, 80, 70], 222, 3, 0),
    ([60, 80, 70], 221, 2, 1),
    ([60, 80, 70], 175, 1, 2),
    ([60, 80, 70], 80, 0, 3),
  ])
  func `a tile shows the group chips that fit, and folds the rest into "+n"`(
    widths: [Double], row: Double, shown: Int, folded: Int
  ) {
    let chips = WorkspaceGrid.chips(
      widths: widths.map { CGFloat($0) }, overflowWidth: 30, fitting: CGFloat(row))
    #expect(chips.shown == shown)
    #expect(chips.folded == folded)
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
