import Foundation
import Testing

@testable import Slashie

struct OnboardingTests {
  private static let workspace = Workspace(name: "Acme", icon: "briefcase")
  private static let unreadable = WorkspaceStore.Problem.unreadable(keptAs: nil)

  @Test(
    arguments: [
      (false, [Workspace](), nil, false, true),
      (true, [], nil, false, false),
      (false, [workspace], nil, false, false),
      (false, [], unreadable, false, false),
      (false, [], nil, true, false),
    ] as [(Bool, [Workspace], WorkspaceStore.Problem?, Bool, Bool)])
  func `shows only when not done, the file loaded, it holds no workspace, outside a test run`(
    completed: Bool, workspaces: [Workspace], problem: WorkspaceStore.Problem?, isTestRun: Bool,
    shows: Bool
  ) {
    #expect(
      Onboarding.shows(
        completed: completed, workspaces: workspaces, storeProblem: problem, isTestRun: isTestRun)
        == shows)
  }

  private static let eperm = CocoaError(
    .fileReadNoPermission, userInfo: [NSUnderlyingErrorKey: POSIXError(.EPERM)])
  private static let eacces = CocoaError(
    .fileReadNoPermission, userInfo: [NSUnderlyingErrorKey: POSIXError(.EACCES)])
  private static let profile = BrowserProfile(directory: "Default", name: "Work", account: nil)

  @Test(
    arguments: [
      ([], Onboarding.FullDiskAccess.notNeededYet),
      ([DetectedBrowser(browser: .chrome, profiles: .success([profile]))], .granted),
      ([DetectedBrowser(browser: .brave, profiles: .success([]))], .granted),
      ([DetectedBrowser(browser: .edge, profiles: .failure(eacces))], .granted),
      (
        [
          DetectedBrowser(browser: .chrome, profiles: .success([profile])),
          DetectedBrowser(browser: .edge, profiles: .failure(eperm)),
        ], .notGranted
      ),
    ] as [([DetectedBrowser], Onboarding.FullDiskAccess)])
  func `full disk access is not granted only on EPERM, and not needed with no Local State`(
    browsers: [DetectedBrowser], state: Onboarding.FullDiskAccess
  ) {
    #expect(Onboarding.FullDiskAccess(browsers) == state)
  }

  @Test func `back shows on every screen but Welcome, and Apps creates the workspace`() {
    #expect(Onboarding.Step.allCases.map(\.showsBack) == [false, true, true, true])
    #expect(
      Onboarding.Step.allCases.map(\.primaryTitle) == [
        "Get Started", "Continue", "Continue", "Create Workspace",
      ])
  }

  @Test(
    arguments: [
      ("", false),
      ("  ", false),
      ("acme", false),
      ("Client A", true),
    ])
  func `continue on Name is disabled for a refused name`(name: String, isEnabled: Bool) {
    #expect(
      Onboarding.isPrimaryEnabled(on: .name, name: name, among: [Self.workspace], checkedApps: [])
        == isEnabled)
  }

  private static let app = CapturedApp(
    url: URL(filePath: "/Applications/Notes.app"), name: "Notes", bundleIdentifier: nil,
    window: .unread)

  @Test(arguments: [([CapturedApp](), false), ([app], true)])
  func `create workspace is disabled with no app checked`(checked: [CapturedApp], isEnabled: Bool) {
    #expect(
      Onboarding.isPrimaryEnabled(on: .apps, name: "Client A", among: [], checkedApps: checked)
        == isEnabled)
  }

  @Test(arguments: [Onboarding.Step.welcome, .permissions])
  func `welcome and permissions always continue`(step: Onboarding.Step) {
    #expect(Onboarding.isPrimaryEnabled(on: step, name: "", among: [], checkedApps: []))
  }
}
