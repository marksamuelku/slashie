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

    var showsBack: Bool { self != .welcome }

    var primaryTitle: String {
      switch self {
      case .welcome: "Get Started"
      case .permissions, .name: "Continue"
      case .apps: "Create Workspace"
      }
    }
  }

  static func isPrimaryEnabled(
    on step: Step, name: String, among workspaces: [Workspace], checkedApps: [CapturedApp]
  ) -> Bool {
    switch step {
    case .welcome, .permissions: true
    case .name: (try? Workspace.validatedName(name, excluding: nil, among: workspaces).get()) != nil
    case .apps: !checkedApps.isEmpty
    }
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
