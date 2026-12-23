import Foundation

/// The decisions behind the Welcome to Slashie window (`docs/specs/onboarding.md`).
enum Onboarding {
  /// Whether the window shows at launch. An unreadable workspaces file was kept aside and may hold
  /// workspaces, and a file that holds one belongs to someone who used Slashie before onboarding
  /// existed.
  static func shows(
    completed: Bool, workspaces: [Workspace], storeProblem: WorkspaceStore.Problem?,
    isTestRun: Bool
  ) -> Bool {
    !completed && workspaces.isEmpty && storeProblem == nil && !isTestRun
  }

  enum Step: Int, CaseIterable {
    case welcome = 1
    case permissions
    case name
    case apps
    case tabs
    case tryIt

    var showsBack: Bool { self != .welcome && self != .tryIt }
    /// Not on Try It: the workspace is saved, so Done skips the rest.
    var showsSkip: Bool { self != .tryIt }

    var primaryTitle: String {
      switch self {
      case .welcome: "Get Started"
      case .permissions, .name, .apps: "Continue"
      case .tabs: "Create Workspace"
      case .tryIt: "Done"
      }
    }
  }

  @MainActor static func isPrimaryEnabled(
    on step: Step, name: String, among workspaces: [Workspace], capture: SessionCapture
  ) -> Bool {
    switch step {
    // A job can be tabs only.
    case .welcome, .permissions, .apps, .tryIt: true
    case .name: (try? Workspace.validatedName(name, excluding: nil, among: workspaces).get()) != nil
    case .tabs: capture.canSave
    }
  }

  /// What shows beside Create Workspace: what it saves, or why it is disabled.
  @MainActor static func createStatus(_ capture: SessionCapture) -> AttributedString {
    guard capture.apps != nil, let session = capture.session else {
      return AttributedString("Reading what’s open…")
    }
    guard !capture.canSave else { return capture.changes(to: nil, group: nil).summary }
    let hasTab = session.profiles.contains {
      $0.tabs?.contains { TabItem.validatedURL($0.address) != nil } == true
    }
    return AttributedString(
      hasTab ? "Choose a tab or go back to add an app." : "Go back to add an app.")
  }

  /// Where Try It's rows tick. Only the hotkey opens the workspace: opening it again from the
  /// popover or the switcher would add a browser window of tabs that are already open.
  enum Reached: Hashable {
    case menuBarPopover
    case quickSwitcher
    /// Keyed by workspace, so after Make Another the first workspace's hotkey doesn't tick the
    /// second's row.
    case hotkey(Workspace.ID)
  }

  struct TryItRow {
    let title: String
    let reached: Reached
  }

  /// A hotkey row is left out when there is no hotkey, or when it is in `taken`: another app holds
  /// the combo, so pressing it would never tick the row.
  static func tryItRows(
    for workspace: Workspace, quickSwitcher: Hotkey?, taken: Set<GlobalHotkeys.Owner>
  ) -> [TryItRow] {
    var rows = [TryItRow(title: "Click the Slashie icon in the menu bar", reached: .menuBarPopover)]
    if let hotkey = workspace.hotkey, !taken.contains(.workspace(workspace.id)) {
      rows.append(TryItRow(title: "Press \(hotkey)", reached: .hotkey(workspace.id)))
    }
    if let quickSwitcher, !taken.contains(.quickSwitcher) {
      rows.append(TryItRow(title: "Press \(quickSwitcher)", reached: .quickSwitcher))
    }
    return rows
  }

  /// The Full Disk Access row. `Permission.fullDiskAccess.isGranted` can't tell Granted from Not
  /// Needed Yet: both are "no EPERM".
  enum FullDiskAccess {
    case granted
    case notGranted
    /// No installed Chromium browser has a `Local State` file.
    case notNeededYet

    /// `browsers` as `ChromiumBrowser.detectInstalled()` gives them: installed, with a
    /// `Local State` file. Only EPERM counts as not granted (record 0003).
    init(_ browsers: [DetectedBrowser]) {
      let refused = browsers.contains {
        guard case .failure(let error) = $0.profiles else { return false }
        return LocalStateFailure(error) == .needsFullDiskAccess
      }
      self = refused ? .notGranted : browsers.isEmpty ? .notNeededYet : .granted
    }
  }
}
