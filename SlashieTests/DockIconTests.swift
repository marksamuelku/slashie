import AppKit
import Testing

@testable import Slashie

@Test(arguments: [
  (changed: 0.1, broughtForward: 0.1, returns: true),
  (changed: 0.1, broughtForward: 5, returns: false),
  (changed: 5, broughtForward: 0.1, returns: false),
])
func `Slashie returns to the front only right after a Dock change that asked for it`(
  changed: TimeInterval, broughtForward: TimeInterval, returns: Bool
) {
  let now = Date.now
  #expect(
    DockIcon.returnsToFront(
      at: now, changed: now - changed, broughtForward: now - broughtForward) == returns)
}

@Test(arguments: [(showsInDock: true, takesFront: false), (showsInDock: false, takesFront: true)])
func `opened again, Slashie asks for the front only when it is out of the Dock`(
  showsInDock: Bool, takesFront: Bool
) {
  #expect(DockIcon.takesFrontWhenReopened(showsInDock: showsInDock) == takesFront)
}

@Test(arguments: [
  (userInitiated: false, policy: NSApplication.ActivationPolicy.accessory, focuses: true),
  (userInitiated: false, policy: .regular, focuses: false),
  (userInitiated: true, policy: .accessory, focuses: false),
])
func `only a scheduled update with Slashie out of the Dock is brought forward`(
  userInitiated: Bool, policy: NSApplication.ActivationPolicy, focuses: Bool
) {
  #expect(DockIcon.focusesUpdate(userInitiated: userInitiated, policy: policy) == focuses)
}
