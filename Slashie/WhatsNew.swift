import Foundation

/// The What's New window's notes and whether it opens at launch. The notes are this release's
/// `docs/releases/v<version>.md`, which the build copies into the app as `WhatsNew.md`, with its
/// images in `v<version>/` beside it.
enum WhatsNew {
  enum Block: Equatable {
    case heading(String)
    /// Inline Markdown rendered: bold, code, links.
    case bullet(AttributedString)
    case paragraph(String)
    /// `path` is relative to the notes and has no extension: the light file is `<path>.png`, the
    /// dark one `<path>-dark.png`.
    case image(alt: String, path: String)
  }

  enum Launch: Equatable {
    case show
    /// Record the version without showing anything.
    case record
    case nothing
  }

  static let version =
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String

  /// Empty when the build bundles no notes, or notes with nothing in them.
  static let bundled: [Block] =
    Bundle.main.url(forResource: "WhatsNew", withExtension: "md")
    .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    .map(blocks) ?? []

  /// This version's entry on the website's What's New page, whose anchors `scripts/whats_new.py`
  /// writes as `v<version>`: the link lands at the top of the page if the two drift. Nil when the
  /// build names no website.
  static func allReleases(website: String?, version: String) -> URL? {
    website.flatMap { URL(string: "\($0)whats-new.html#v\(version)") }
  }

  /// Never shows while onboarding isn't completed, so Welcome shows alone: on a fresh install,
  /// or after an update when onboarding was quit before it ended. Someone upgrading from a build
  /// without `lastSeenVersion` has finished onboarding, so they see the notes.
  static func launch(
    version: String, lastSeen: String?, onboardingCompleted: Bool, hasNotes: Bool
  ) -> Launch {
    if lastSeen == version { return .nothing }
    if !onboardingCompleted { return .record }
    return hasNotes ? .show : .record
  }

  /// `###` lines are headings, `- ` lines bullets, `![alt](v<version>/<name>.png)` lines images,
  /// and any other non-empty line a paragraph.
  static func blocks(_ notes: String) -> [Block] {
    notes.split(whereSeparator: \.isNewline).compactMap { raw in
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("### ") {
        return .heading(line.dropFirst(4).trimmingCharacters(in: .whitespaces))
      }
      if line.hasPrefix("- ") {
        let text = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
        let markdown = try? AttributedString(
          markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        return .bullet(markdown ?? AttributedString(text))
      }
      if let image = line.wholeMatch(of: /!\[([^\[\]]+)\]\(([^()]+)\.png\)/) {
        return .image(alt: String(image.1), path: String(image.2))
      }
      return line.isEmpty ? nil : .paragraph(line)
    }
  }
}
