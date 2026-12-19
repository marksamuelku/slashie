import Foundation

/// `slashie://open/<workspace>`, the link launchers such as Raycast and Alfred open a workspace
/// with. It only opens: no link creates, edits or deletes anything
/// (`docs/decisions/0017-links-only-open.md`).
enum WorkspaceLink {
  /// The workspace name an open link gives, percent-decoded and on one line, as saved names are;
  /// nil for any other link. The scheme isn't checked: macOS hands Slashie only its own, and Debug
  /// builds have their own.
  static func name(in url: URL) -> String? {
    guard url.host() == "open" else { return nil }
    // The whole path, not its last component: a name can hold an encoded slash.
    let name = String(url.path(percentEncoded: false).dropFirst()).oneLine
    return name.isEmpty ? nil : name
  }

  /// The workspace called `name`, ignoring case and diacritics. Names are unique only up to case,
  /// so "Resume" and "Résumé" can both exist: a name differing at most in case wins, then the
  /// first in grid order. Saved names are compared on one line, as `name` is: a hand-edited or old
  /// workspaces file can hold one with a line break.
  static func workspace(named name: String, among workspaces: [Workspace]) -> Workspace? {
    workspaces.first { $0.name.oneLine.compare(name, options: .caseInsensitive) == .orderedSame }
      ?? workspaces.first {
        $0.name.oneLine.compare(name, options: [.caseInsensitive, .diacriticInsensitive])
          == .orderedSame
      }
  }
}
