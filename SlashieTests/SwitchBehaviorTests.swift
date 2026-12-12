import Foundation
import Testing

@testable import Slashie

struct SwitchBehaviorTests {
  private static let bundleIdentifiers = [
    "Notes": "com.apple.Notes", "Slack": "com.tinyspeck.slackmacgap", "Music": "com.apple.Music",
    "Finder": "com.apple.finder", "Chrome": "com.google.Chrome", "Safari": "com.apple.Safari",
    "Slashie": "dev.marksamuelku.Slashie",
  ]

  private func app(_ name: String, isEnabled: Bool = true) -> Item {
    Item(
      isEnabled: isEnabled,
      kind: .app(AppItem(url: URL(filePath: "/Applications/\(name).app"), name: name)))
  }

  /// The running apps `behavior` touches when a workspace listing `opening` opens beside one
  /// listing `other`.
  private func touched(
    _ behavior: SwitchBehavior, opening: [Item] = [], other: [Item],
    running: [String] = Array(bundleIdentifiers.keys), isAccessibilityGranted: Bool = true
  ) -> Set<String> {
    let workspaces = [opening, other].map {
      Workspace(name: "", icon: "briefcase", groups: [LaunchGroup(items: $0)])
    }
    let pids = behavior.apps(
      opening: workspaces[0].id, among: workspaces,
      running: running.enumerated().map {
        SwitchBehavior.RunningApp(
          bundleIdentifier: Self.bundleIdentifiers[$1]!, processIdentifier: pid_t($0))
      },
      isAccessibilityGranted: isAccessibilityGranted,
      ownBundleIdentifier: "dev.marksamuelku.Slashie",
      bundleIdentifier: { Self.bundleIdentifiers[$0.deletingPathExtension().lastPathComponent] })
    return Set(pids.map { running[Int($0)] })
  }

  @Test func `keep others open touches nothing`() {
    #expect(touched(.keep, other: [app("Notes")]).isEmpty)
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `another workspace's running app is hidden or quit`(behavior: SwitchBehavior) {
    #expect(touched(behavior, other: [app("Notes")]) == ["Notes"])
  }

  @Test func `an app the opening workspace lists, even turned off, is left alone`() {
    #expect(
      touched(
        .hide, opening: [app("Slack", isEnabled: false)], other: [app("Slack"), app("Notes")])
        == ["Notes"])
  }

  @Test func `an app another workspace has turned off isn't that workspace's`() {
    #expect(touched(.hide, other: [app("Notes", isEnabled: false)]).isEmpty)
  }

  @Test func `an app no workspace lists, or one not running, is never touched`() {
    #expect(touched(.quit, other: [app("Notes"), app("Gone")], running: ["Music"]).isEmpty)
  }

  @Test(arguments: [SwitchBehavior.hide, .quit])
  func `browsers and Slashie are never touched, even when listed`(behavior: SwitchBehavior) {
    #expect(touched(behavior, other: [app("Chrome"), app("Safari"), app("Slashie")]).isEmpty)
  }

  @Test(arguments: [(SwitchBehavior.hide, ["Finder"]), (.quit, [])])
  func `Finder is hidden but never quit`(behavior: SwitchBehavior, expected: [String]) {
    #expect(touched(behavior, other: [app("Finder")]) == Set(expected))
  }

  @Test(arguments: [(SwitchBehavior.hide, []), (.quit, ["Notes"])])
  func `without Accessibility nothing is hidden, and apps still quit`(
    behavior: SwitchBehavior, expected: [String]
  ) {
    #expect(
      touched(behavior, other: [app("Notes")], isAccessibilityGranted: false) == Set(expected))
  }
}
