import Foundation
import Testing

@testable import Slashie

struct WorkspaceSettingsSectionTests {
  private let app = Item(
    kind: .app(AppItem(url: URL(filePath: "/Applications/Notes.app"), name: "Notes")))
  private let tab = Item(
    kind: .tab(TabItem(title: "Board", url: URL(string: "https://e.com/board")!)))

  private var workspace: Workspace {
    Workspace(name: "Acme", icon: "briefcase", groups: [LaunchGroup(items: [app, tab])])
  }

  private var withSavedLayout: Workspace {
    var workspace = workspace
    workspace.updateItem(app.id) {
      guard case .app(var app) = $0.kind else { return }
      app.frame = WindowFrame(
        display: TargetDisplay(id: UUID(), name: "Studio Display"),
        displaySize: WindowFrame.Size(width: 2560, height: 1440), x: 0, y: 0, width: 800,
        height: 600)
      $0.kind = .app(app)
    }
    return workspace
  }

  private func problems(
    _ workspace: Workspace, profileProblem: String? = nil, isHotkeyTaken: Bool = false,
    default: SwitchBehavior = .keep, isAccessibilityGranted: Bool = false,
    failures: [Item.ID: String] = [:]
  ) -> [String] {
    WorkspaceSettingsSection.problems(
      workspace, profileProblem: profileProblem, isHotkeyTaken: isHotkeyTaken, default: `default`,
      isAccessibilityGranted: isAccessibilityGranted, failures: failures
    ).map { "\($0.setting): \($0.message)" }
  }

  @Test(
    arguments: [
      (nil, .keep, "Keep Others Open · No saved layout"),
      (nil, .hide, "Hide Others · No saved layout"),
      (nil, .quit, "Quit Others · No saved layout"),
      (.keep, .quit, "Keep Others Open · No saved layout"),
    ] as [(SwitchBehavior?, SwitchBehavior, String)])
  func `the summary names the behavior in effect`(
    override: SwitchBehavior?, default: SwitchBehavior, expected: String
  ) {
    var workspace = workspace
    workspace.switchBehavior = override
    #expect(WorkspaceSettingsSection.summary(workspace, default: `default`) == expected)
  }

  @Test func `the summary says when an app has a saved position`() {
    #expect(
      WorkspaceSettingsSection.summary(withSavedLayout, default: .keep)
        == "Keep Others Open · Layout saved")
  }

  @Test func `a workspace that needs no permission shows no problem without one`() {
    #expect(problems(workspace) == [])
  }

  @Test func `every card's problem shows, in the cards' order`() {
    var workspace = withSavedLayout
    workspace.hotkey = Hotkey(keyCode: 18, modifiers: 6400, key: "1")
    #expect(
      problems(
        workspace, profileProblem: "Brave isn’t installed.", isHotkeyTaken: true, default: .hide)
        == [
          "browserProfile: Brave isn’t installed.",
          "hotkey: Hotkey ⌃⌥⌘1 is taken by another app.",
          "switchBehavior: Hiding and closing browser windows need Accessibility.",
          "windowLayout: Window layout and hiding need Accessibility. Apps and tabs still open without it.",
        ])
  }

  @Test func `a workspace's own choice decides whether hiding needs Accessibility`() {
    var workspace = workspace
    workspace.switchBehavior = .keep
    #expect(problems(workspace, default: .quit) == [])
    workspace.switchBehavior = .quit
    #expect(problems(workspace, default: .keep).count == 1)
  }

  @Test func `a target display needs Accessibility`() {
    var workspace = workspace
    workspace.groups[0].display = TargetDisplay(id: UUID(), name: "Studio Display")
    #expect(problems(workspace).count == 1)
  }

  @Test func `with Accessibility granted neither card that uses it has a problem`() {
    #expect(problems(withSavedLayout, default: .hide, isAccessibilityGranted: true) == [])
  }

  @Test func `an open without a browser profile asks for one until it is picked`() {
    var workspace = workspace
    let failures = [tab.id: LaunchPlan.missingProfileMessage]
    #expect(
      problems(workspace, failures: failures)
        == ["browserProfile: Choose a browser profile to open this workspace’s tabs."])
    workspace.browserProfile = .safari
    #expect(problems(workspace, failures: failures) == [])
  }

  @Test func `a tab turned off since the open no longer asks for a profile`() {
    var workspace = workspace
    workspace.updateItem(tab.id) { $0.isEnabled = false }
    #expect(problems(workspace, failures: [tab.id: LaunchPlan.missingProfileMessage]) == [])
  }

  @Test func `a tab or an app that failed for another reason doesn't ask for a profile`() {
    let failures = [tab.id: "Brave isn’t installed.", app.id: "Notes wasn’t found."]
    #expect(problems(workspace, failures: failures) == [])
  }
}
