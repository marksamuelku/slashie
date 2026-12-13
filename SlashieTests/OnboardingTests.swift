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

  @Test func `profile rows list each profile, each unreadable browser, then Safari`() {
    let rows = Onboarding.profileRows([
      DetectedBrowser(
        browser: .chrome,
        profiles: .success([
          Self.profile, BrowserProfile(directory: "Profile 2", name: "Home", account: nil),
        ])),
      DetectedBrowser(browser: .brave, profiles: .success([])),
      DetectedBrowser(browser: .edge, profiles: .failure(Self.eperm)),
    ])

    #expect(
      rows == [
        .init(title: "Google Chrome · Work", status: .ready),
        .init(title: "Google Chrome · Home", status: .ready),
        .init(title: "Microsoft Edge", status: .needsFullDiskAccess),
        .init(title: "Safari · Default", status: .ready),
      ])
  }

  @Test func `a browser refused for another reason carries Settings' note`() {
    let rows = Onboarding.profileRows([
      DetectedBrowser(browser: .brave, profiles: .failure(Self.eacces))
    ])

    #expect(
      rows[0]
        == .init(
          title: "Brave",
          status: .unreadable(note: LocalStateFailure(Self.eacces).note(for: .brave))))
    #expect(rows.count == 2)
  }

  @Test(arguments: [(1, "1 profile found"), (3, "3 profiles found")])
  func `the profile count is singular for one`(count: Int, text: String) {
    #expect(Onboarding.profileCount(count) == text)
  }

  @Test func `back is disabled on step 1, and the primary button finishes on step 3`() {
    #expect(!Onboarding.Step.overview.canGoBack)
    #expect(Onboarding.Step.permissions.canGoBack)
    #expect(Onboarding.Step.overview.primaryTitle == "Continue")
    #expect(Onboarding.Step.permissions.primaryTitle == "Continue")
    #expect(Onboarding.Step.firstWorkspace.primaryTitle == "Finish Setup")
  }
}
