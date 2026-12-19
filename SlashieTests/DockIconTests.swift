import Foundation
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
