import SwiftUI
import Testing

@testable import Slashie

struct QuickSwitcherPanelTests {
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
    hub.add(Workspace(name: "Studio", icon: "star", groups: [LaunchGroup(items: [app])]))
    var closes = 0
    let window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 680, height: 500), styleMask: .titled,
      backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    let host = NSHostingView(
      rootView: QuickSwitcherView(hub: hub, close: { closes += 1 }, fit: { _ in }))
    window.contentView = host
    window.layoutIfNeeded()
    func field(in view: NSView) -> NSTextField? {
      view as? NSTextField ?? view.subviews.lazy.compactMap(field).first
    }
    window.makeFirstResponder(try #require(field(in: host)))
    // The first row is selected a turn after the view appears.
    try await Task.sleep(for: .milliseconds(100))

    window.sendEvent(try returnKeyDown(isRepeat: true))
    #expect(hub.activeWorkspace == nil)
    #expect(closes == 0)

    window.sendEvent(try returnKeyDown(isRepeat: false))
    #expect(hub.activeWorkspace == hub.selection)
    #expect(closes == 1)
  }

  private func returnKeyDown(isRepeat: Bool) throws -> NSEvent {
    try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: isRepeat,
        keyCode: 36))
  }
}
