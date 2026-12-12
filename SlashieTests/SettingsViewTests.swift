import ServiceManagement
import Testing

@testable import Slashie

struct SettingsViewTests {
  @Test(arguments: [
    // Turned off in Login Items, with no turn-on here: off, and no hint.
    (SMAppService.Status.requiresApproval, LaunchAtLogin.off, false, LaunchAtLogin.off),
    (.requiresApproval, .off, true, .awaitingApproval),
    // Coming back from System Settings without allowing it keeps the hint.
    (.requiresApproval, .awaitingApproval, false, .awaitingApproval),
    // Turned off here while waiting: unregistered.
    (.notRegistered, .awaitingApproval, false, .off),
    (.enabled, .awaitingApproval, false, .on),
    // Allowed, then turned off again in Login Items.
    (.requiresApproval, .on, false, .off),
  ])
  func `launch at login waits for approval only after a turn-on here`(
    status: SMAppService.Status, previous: LaunchAtLogin, turningOn: Bool, expected: LaunchAtLogin
  ) {
    #expect(LaunchAtLogin(status, after: previous, turningOn: turningOn) == expected)
  }
}
