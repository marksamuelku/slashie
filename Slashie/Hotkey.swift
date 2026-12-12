import AppKit
import Carbon.HIToolbox

/// A global key combination: Carbon's key code and modifier mask, which registering it takes, and
/// the key's name for display.
struct Hotkey: Codable, Hashable, CustomStringConvertible {
  var keyCode: UInt32
  var modifiers: UInt32
  /// The key as recorded ("1", "K", "Space"): the key code alone doesn't say which character the
  /// keyboard layout puts there.
  var key: String

  /// ⌃⌥⌘1 to ⌃⌥⌘9, the hotkeys the first nine workspaces get.
  // Listed one by one: the digit key codes aren't in order.
  static let defaults = zip(
    [
      kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7,
      kVK_ANSI_8, kVK_ANSI_9,
    ], 1...9
  ).map {
    Hotkey(
      keyCode: UInt32($0), modifiers: UInt32(controlKey | optionKey | cmdKey), key: "\($1)")
  }

  /// ⌃⌥Space, the quick switcher's hotkey until it is rebound or cleared.
  static let quickSwitcherDefault = Hotkey(
    keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey), key: "Space")

  /// The first default that neither a workspace in `workspaces` nor the quick switcher holds.
  static func firstFreeDefault(among workspaces: [Workspace], quickSwitcher: Hotkey?) -> Hotkey? {
    defaults.first { hotkey in
      hotkey != quickSwitcher && !workspaces.contains { $0.hotkey == hotkey }
    }
  }

  /// The combo `event` types, or nil with fewer than two of ⌃, ⌥ and ⌘: one alone is what apps
  /// use for their own commands (⌘Q, ⌘C), accented letters (⌥E) and text editing (⌃A), and a
  /// global hotkey would take it away from every app.
  init?(_ event: NSEvent) {
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    guard flags.intersection([.command, .option, .control]).rawValue.nonzeroBitCount >= 2 else {
      return nil
    }
    keyCode = UInt32(event.keyCode)
    modifiers = Self.symbols.reduce(0) { mask, modifier in
      flags.contains(modifier.flag) ? mask | modifier.carbon : mask
    }
    key =
      Self.keyNames[Int(event.keyCode)]
      ?? event.characters(byApplyingModifiers: [])?.uppercased() ?? "?"
  }

  init(keyCode: UInt32, modifiers: UInt32, key: String) {
    self.keyCode = keyCode
    self.modifiers = modifiers
    self.key = key
  }

  /// In the order macOS menus show them.
  private static let symbols: [(flag: NSEvent.ModifierFlags, carbon: UInt32, symbol: String)] = [
    (.control, UInt32(controlKey), "⌃"), (.option, UInt32(optionKey), "⌥"),
    (.shift, UInt32(shiftKey), "⇧"), (.command, UInt32(cmdKey), "⌘"),
  ]

  // Keys whose character is blank or a private-use code point.
  private static let keyNames: [Int: String] = [
    kVK_Space: "Space", kVK_Escape: "⎋", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
    kVK_ForwardDelete: "⌦",
    kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
    kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
  ]

  var description: String {
    Self.symbols.filter { modifiers & $0.carbon != 0 }.map(\.symbol).joined() + key
  }

  // The key name is only a label: the same key code and modifiers are one combo on any layout.
  static func == (lhs: Hotkey, rhs: Hotkey) -> Bool {
    lhs.keyCode == rhs.keyCode && lhs.modifiers == rhs.modifiers
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(keyCode)
    hasher.combine(modifiers)
  }
}
