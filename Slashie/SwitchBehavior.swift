import Foundation

/// What opening a whole workspace does to the apps of every other workspace
/// (`docs/specs/switch-behavior.md`).
enum SwitchBehavior: String, Codable, CaseIterable {
  case keep, hide, quit

  var title: String {
    switch self {
    case .keep: "Keep Others Open"
    case .hide: "Hide Others"
    case .quit: "Quit Others"
    }
  }

  struct RunningApp: Equatable {
    let bundleIdentifier: String
    let processIdentifier: pid_t
  }

  /// The running apps that opening workspace `opening` hides or quits: those an enabled item of
  /// another workspace names, unless the opening workspace lists them too (on or off), they are a
  /// browser (handled per profile window instead) or Slashie itself. Finder is hidden but never
  /// quit, since it only relaunches. Without Accessibility nothing is hidden.
  /// `bundleIdentifier` reads an item's bundle; nil (the bundle is gone) skips the item.
  func apps(
    opening: Workspace.ID, among workspaces: [Workspace], running: [RunningApp],
    isAccessibilityGranted: Bool, ownBundleIdentifier: String?,
    bundleIdentifier: (URL) -> String?
  ) -> [pid_t] {
    guard self == .quit || (self == .hide && isAccessibilityGranted) else { return [] }
    func identifiers(_ apps: [(item: Item, app: AppItem)]) -> Set<String> {
      Set(apps.compactMap { bundleIdentifier($0.app.url) })
    }
    let others = identifiers(
      workspaces.filter { $0.id != opening }.flatMap(\.apps).filter(\.item.isEnabled))
    let touched = others.subtracting(
      identifiers(workspaces.filter { $0.id == opening }.flatMap(\.apps))
        .union(ChromiumBrowser.allCases.map(\.bundleIdentifier))
        .union([BrowserTarget.safariBundleIdentifier])
        .union([ownBundleIdentifier].compactMap(\.self))
        .union(self == .quit ? ["com.apple.finder"] : []))
    return running.filter { touched.contains($0.bundleIdentifier) }.map(\.processIdentifier)
  }
}
