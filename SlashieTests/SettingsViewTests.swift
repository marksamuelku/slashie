import Foundation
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

  @Test func `the last update check reads as a relative date and time`() throws {
    let locale = Locale(identifier: "en_US")
    let timeZone = try #require(TimeZone(identifier: "UTC"))
    let longAgo = try #require(
      DateComponents(
        calendar: Calendar(identifier: .gregorian), timeZone: timeZone, year: 2020, month: 1,
        day: 2, hour: 9, minute: 12
      ).date)
    #expect(
      SettingsView.lastCheckedLine(nil, locale: locale, timeZone: timeZone) == "Not checked yet.")
    let today = SettingsView.lastCheckedLine(.now, locale: locale, timeZone: timeZone)
    #expect(today.hasPrefix("Checked today at "))
    #expect(today.hasSuffix("."))
    #expect(
      SettingsView.lastCheckedLine(longAgo, locale: locale, timeZone: timeZone)
        .hasPrefix("Checked Jan 2, 2020 at 9:12"))
  }

  @Test func `a browser profile names the workspaces that use it`() {
    #expect(SettingsView.usedByLine([]) == "Not used")
    #expect(SettingsView.usedByLine(["Client A"]) == "Used by Client A")
    #expect(
      SettingsView.usedByLine(["Client A", "Side Project"]) == "Used by Client A, Side Project")
  }
}
