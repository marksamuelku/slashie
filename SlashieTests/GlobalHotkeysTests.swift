import Testing

@testable import Slashie

@MainActor struct GlobalHotkeysTests {
  @Test func `two workspaces sharing an id sync without trapping`() {
    let acme = Workspace(name: "Acme", icon: "briefcase", hotkey: Hotkey.defaults[0])
    var pasted = acme
    pasted.hotkey = Hotkey.defaults[1]
    let hotkeys = GlobalHotkeys()

    hotkeys.sync([acme, pasted], quickSwitcher: .quickSwitcherDefault)

    #expect(hotkeys.taken.isEmpty)
  }
}
