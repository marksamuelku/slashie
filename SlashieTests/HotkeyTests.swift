import AppKit
import Carbon.HIToolbox
import Testing

@testable import Slashie

struct HotkeyTests {
  // Raw flags: the option set isn't Sendable, which test arguments must be.
  @Test(arguments: [
    (NSEvent.ModifierFlags().rawValue, nil),
    (NSEvent.ModifierFlags.shift.rawValue, nil),
    (NSEvent.ModifierFlags([.command, .shift]).rawValue, nil),
    (NSEvent.ModifierFlags([.option, .command, .shift]).rawValue, "⌥⇧⌘K"),
    (NSEvent.ModifierFlags([.command, .control]).rawValue, "⌃⌘K"),
  ])
  func `a hotkey needs two of ⌃, ⌥ and ⌘`(modifiers: UInt, expected: String?) throws {
    let event = try #require(
      NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: modifiers),
        timestamp: 0, windowNumber: 0,
        context: nil, characters: "k", charactersIgnoringModifiers: "k", isARepeat: false,
        keyCode: UInt16(kVK_ANSI_K)))

    #expect(Hotkey(event)?.description == expected)
  }
}
