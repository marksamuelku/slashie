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
  private static let profile = BrowserProfile(directory: "Default", name: "Work")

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

  @Test func `back shows on every screen but Welcome and Try It, and Tabs creates the workspace`() {
    #expect(Onboarding.Step.allCases.map(\.showsBack) == [false, true, true, true, true, false])
    #expect(Onboarding.Step.allCases.map(\.showsSkip) == [true, true, true, true, true, false])
    #expect(
      Onboarding.Step.allCases.map(\.primaryTitle) == [
        "Get Started", "Continue", "Continue", "Continue", "Create Workspace", "Done",
      ])
  }

  @MainActor
  @Test(
    arguments: [
      ("", false),
      ("  ", false),
      ("acme", false),
      ("Client A", true),
    ])
  func `continue on Name is disabled for a refused name`(name: String, isEnabled: Bool) {
    #expect(
      Onboarding.isPrimaryEnabled(
        on: .name, name: name, among: [Self.workspace], capture: SessionCapture(savingTo: nil))
        == isEnabled)
  }

  private static let app = CapturedApp(
    url: URL(filePath: "/Applications/Notes.app"), name: "Notes", bundleIdentifier: nil,
    window: .unread)

  @MainActor
  @Test func `create workspace waits until the capture can be saved`() {
    let capture = SessionCapture(savingTo: nil)
    let isEnabled = {
      Onboarding.isPrimaryEnabled(on: .tabs, name: "Client A", among: [], capture: capture)
    }
    #expect(!isEnabled())

    capture.list([Self.app])
    capture.list(SessionTabs(), browsers: [])
    #expect(isEnabled())
  }

  private static func open(_ tabs: [CapturedTab]?) -> SessionTabs {
    SessionTabs(
      profiles: [OpenProfile(browser: .chrome, profile: profile, tabs: tabs)],
      frontmost: .chromium(.chrome, profileDirectory: "Default"))
  }
  private static let plan = CapturedTab(title: "Plan", address: "https://example.com/plan")
  private static let settings = CapturedTab(title: "Settings", address: "chrome://settings")

  @MainActor
  @Test(
    arguments: [
      // The apps and the session read, nil while reading; whether what is listed stays checked.
      (nil, open([plan]), true, "Reading what’s open…"),
      ([app], nil, true, "Reading what’s open…"),
      ([app], open([plan, settings]), true, "1 app · 1 tab"),
      ([app], SessionTabs(), true, "1 app"),
      ([], open([plan, plan]), true, "1 tab"),
      ([app], open([plan]), false, "Choose a tab or go back to add an app."),
      // No browser or Safari only, a browser that refused Automation, and no web page.
      ([], SessionTabs(), true, "Go back to add an app."),
      ([], open(nil), true, "Go back to add an app."),
      ([], open([settings]), true, "Go back to add an app."),
    ] as [([CapturedApp]?, SessionTabs?, Bool, String)])
  func `beside Create Workspace shows what it saves, or what is missing`(
    apps: [CapturedApp]?, session: SessionTabs?, keepsChecks: Bool, status: String
  ) {
    let capture = SessionCapture(savingTo: nil)
    if let apps { capture.list(apps) }
    if let session { capture.list(session, browsers: []) }
    if !keepsChecks {
      capture[isAppChecked: Self.app] = false
      capture.profile = nil
    }

    #expect(String(Onboarding.createStatus(capture).characters) == status)
  }

  private static let hotkey = Hotkey.defaults[0]
  private static let switcher = Hotkey.quickSwitcherDefault

  @Test(
    arguments: [
      // The workspace's hotkey, the switcher's, which didn't register; the rows after the menu bar's.
      (hotkey, switcher, [], ["Press \(hotkey)", "Press \(switcher)"]),
      (nil, switcher, [], ["Press \(switcher)"]),
      (hotkey, nil, [], ["Press \(hotkey)"]),
      (hotkey, switcher, [.workspace(workspace.id)], ["Press \(switcher)"]),
      (hotkey, switcher, [.quickSwitcher], ["Press \(hotkey)"]),
    ] as [(Hotkey?, Hotkey?, Set<GlobalHotkeys.Owner>, [String])])
  func `try it leaves out a hotkey row with no hotkey or one that didn't register`(
    hotkey: Hotkey?, switcher: Hotkey?, taken: Set<GlobalHotkeys.Owner>, rows: [String]
  ) {
    var workspace = Self.workspace
    workspace.hotkey = hotkey

    let titles = Onboarding.tryItRows(for: workspace, quickSwitcher: switcher, taken: taken)
      .map(\.title)

    #expect(titles == ["Click the Slashie icon in the menu bar"] + rows)
  }
}
