import Foundation
import Testing

@testable import Slashie

struct BrowserProfileCardTests {
  private let target = BrowserTarget.chromium(.chrome, profileDirectory: "Profile 2")

  private func problem(
    _ target: BrowserTarget?, _ browsers: [DetectedBrowser], isInstalled: Bool = true
  ) -> String? {
    BrowserProfileCard.savedProblem(
      of: target, browsers: browsers, isInstalled: { _ in isInstalled }
    )?.message
  }

  private func chrome(_ directories: String...) -> DetectedBrowser {
    DetectedBrowser(
      browser: .chrome,
      profiles: .success(directories.map { BrowserProfile(directory: $0, name: "Work") }))
  }

  @Test func `a saved profile that can't be opened says why`() {
    let unreadable = DetectedBrowser(
      browser: .chrome, profiles: .failure(CocoaError(.fileReadNoPermission)))

    #expect(problem(target, [chrome("Default", "Profile 2")]) == nil)
    #expect(
      problem(target, [chrome("Default")]) == "This profile no longer exists in Google Chrome.")
    #expect(
      problem(target, [unreadable]) == "Can’t read Google Chrome’s profiles to find this one.")
    #expect(problem(target, [], isInstalled: false) == "Google Chrome isn’t installed.")
  }

  @Test func `another browser's unreadable profiles are no problem of this workspace's`() {
    let brave = DetectedBrowser(
      browser: .brave, profiles: .failure(CocoaError(.fileReadNoPermission)))

    #expect(problem(target, [chrome("Profile 2"), brave]) == nil)
    #expect(problem(.safari, [brave]) == nil)
    #expect(problem(nil, [brave]) == nil)
  }
}
