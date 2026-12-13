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
    case overview = 1
    case permissions
    case firstWorkspace

    var title: String {
      switch self {
      case .overview: "Overview"
      case .permissions: "Permissions & Browsers"
      case .firstWorkspace: "First Workspace"
      }
    }

    var canGoBack: Bool { self != .overview }
    var primaryTitle: String { self == .firstWorkspace ? "Finish Setup" : "Continue" }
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

  struct ProfileRow: Equatable {
    enum Status: Equatable {
      case ready
      case needsFullDiskAccess
      /// `note` is what Settings › Browser Profiles says about the browser.
      case unreadable(note: String)
    }

    let title: String
    let status: Status
  }

  /// A browser whose `Local State` lists no profiles gets no row, as in Settings. Safari is
  /// always last.
  static func profileRows(_ browsers: [DetectedBrowser]) -> [ProfileRow] {
    browsers.flatMap { detected -> [ProfileRow] in
      let browser = detected.browser.rawValue
      switch detected.profiles {
      case .success(let profiles):
        return profiles.map { ProfileRow(title: "\(browser) · \($0.name)", status: .ready) }
      case .failure(let error):
        let failure = LocalStateFailure(error)
        return [
          ProfileRow(
            title: browser,
            status: failure == .needsFullDiskAccess
              ? .needsFullDiskAccess : .unreadable(note: failure.note(for: detected.browser)))
        ]
      }
    } + [ProfileRow(title: "Safari · Default", status: .ready)]
  }

  static func profileCount(_ count: Int) -> String {
    "\(count) \(count == 1 ? "profile" : "profiles") found"
  }
}
