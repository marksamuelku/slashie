import AppKit
import Testing

@testable import Slashie

struct MenuBarItemTests {
  @Test(
    arguments: [
      (.rightMouseUp, [], true),
      (.leftMouseUp, .control, true),
      (.leftMouseUp, [], false),
      (.leftMouseUp, .command, false),
      // VoiceOver's press comes with no mouse event.
      (nil, .control, false),
    ] as [(NSEvent.EventType?, NSEvent.ModifierFlags, Bool)])
  func `a right-click or a Control-click opens the menu`(
    type: NSEvent.EventType?, modifiers: NSEvent.ModifierFlags, opens: Bool
  ) {
    #expect(MenuBarItem.opensMenu(type, modifiers: modifiers) == opens)
  }
}
