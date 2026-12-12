import Foundation
import Network

struct Workspace: Codable, Identifiable, Hashable {
  var id = UUID()
  var name: String
  /// An SF Symbol name.
  var icon: String
  /// Apps and tabs in one ordered list; launch groups will split it later.
  var items: [Item] = []
  /// Where the tabs open; nil until one is chosen. Optional so files saved before it decode.
  var browserProfile: BrowserTarget?
  /// Opens the workspace from any app; nil when none is set or it was cleared.
  var hotkey: Hotkey?

  /// The SF Symbols a workspace can use, with the name VoiceOver reads for each.
  static let icons: [(symbol: String, label: String)] = [
    ("briefcase", "Briefcase"), ("building.2", "Building"), ("house", "House"),
    ("bed.double", "Bed"), ("cart", "Cart"), ("doc.text", "Document"), ("chart.bar", "Chart"),
    ("paintbrush", "Paintbrush"), ("hammer", "Hammer"), ("graduationcap", "Graduation Cap"),
    ("heart", "Heart"), ("star", "Star"),
  ]

  var apps: [(item: Item, app: AppItem)] {
    items.compactMap { if case .app(let app) = $0.kind { ($0, app) } else { nil } }
  }
  var tabs: [(item: Item, tab: TabItem)] {
    items.compactMap { if case .tab(let tab) = $0.kind { ($0, tab) } else { nil } }
  }

  /// Reorders tabs among the positions tabs already hold, leaving apps where they are.
  mutating func moveTabs(fromOffsets source: IndexSet, toOffset destination: Int) {
    let slots = items.indices.filter { if case .tab = items[$0].kind { true } else { false } }
    var reordered = slots.map { items[$0] }
    reordered.move(fromOffsets: source, toOffset: destination)
    for (slot, tab) in zip(slots, reordered) { items[slot] = tab }
  }

  /// A copy with fresh ids, named so it doesn't clash with `existing`.
  func duplicated(among existing: [Workspace]) -> Workspace {
    let isTaken = { (candidate: String) in
      Self.validatedName(candidate, excluding: nil, among: existing) == .failure(.duplicate)
    }
    let stripped = name.replacing(#/ copy( \d+)?$/#.ignoresCase(), with: "")
    // "Budget copy 2024" is a name of its own unless a "Budget copy" puts it in a copy series.
    let base = isTaken("\(stripped) copy") ? stripped : name
    var copyName = "\(base) copy"
    var number = 2
    while isTaken(copyName) {
      copyName = "\(base) copy \(number)"
      number += 1
    }
    var copy = Workspace(name: copyName, icon: icon, items: items, browserProfile: browserProfile)
    for index in copy.items.indices { copy.items[index].id = UUID() }
    return copy
  }

  /// The trimmed name, or the message to show under the field.
  static func validatedName(
    _ name: String, excluding id: Workspace.ID?, among existing: [Workspace]
  ) -> Result<String, NameError> {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return .failure(.empty) }
    let clashes = existing.contains {
      $0.id != id && $0.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
    }
    return clashes ? .failure(.duplicate) : .success(trimmed)
  }

  enum NameError: Error {
    case empty, duplicate

    var message: String {
      switch self {
      case .empty: "Enter a name."
      case .duplicate: "A workspace with this name already exists."
      }
    }
  }
}

struct Item: Codable, Identifiable, Hashable {
  var id = UUID()
  var isEnabled = true
  var kind: Kind

  enum Kind: Hashable {
    case app(AppItem)
    case tab(TabItem)
  }
}

struct AppItem: Codable, Hashable {
  /// The `.app` bundle.
  var url: URL
  var name: String
  /// Documents, folders and web URLs the app opens with.
  var opens: [URL] = []
  var note = ""

  /// Appends a web URL unless `opens` already lists the same page: an empty path and "/" are one
  /// page (`example.com` and `example.com/`), and so are schemes and hosts that differ only in
  /// case (`HTTPS://EXAMPLE.com`) or by a host's trailing dot (`example.com.`); any other
  /// difference is another.
  /// Returns the URL already listed, as `opens` spells it, or nil when `url` was appended.
  mutating func addWebURL(_ url: URL) -> URL? {
    func page(_ url: URL) -> URLComponents? {
      guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
      if parts.path.isEmpty { parts.path = "/" }
      parts.scheme = parts.scheme?.lowercased()
      if let host = parts.encodedHost?.lowercased() {
        parts.encodedHost = host.hasSuffix(".") ? String(host.dropLast()) : host
      }
      return parts
    }
    if let listed = opens.first(where: { page($0) == page(url) }) { return listed }
    opens.append(url)
    return nil
  }

  /// Appends the files and folders `opens` doesn't list yet, in the order given.
  /// Returns the last of `urls` when every one was already listed, or nil when any was appended.
  mutating func addFiles(_ urls: [URL]) -> URL? {
    let new = urls.filter { !opens.contains($0) }
    opens += new
    return new.isEmpty ? urls.last : nil
  }
}

struct TabItem: Codable, Hashable {
  var title: String
  var url: URL

  /// The title on one line, each run of line breaks and the spaces or tabs around it made one
  /// space, so the tab row shows all of it; the site's address when nothing but whitespace is left.
  static func validatedTitle(_ text: String, for url: URL) -> String {
    // Split and trim, not a regex: a regex retries from every space in a long run (quadratic),
    // and it matches a space with a combining mark as one space, which drops the mark.
    let title = text.split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
    return title.isEmpty ? url.displayName : title
  }

  /// An http(s) URL with a host; a bare `example.com/path` gets `https://`. A one-word host
  /// (`http://wiki`) is accepted only with its scheme typed. Whitespace is trimmed from the ends
  /// and refused inside, as are control and invisible format characters.
  static func validatedURL(_ text: String) -> URL? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    // The parser percent-encodes whitespace and invisible characters (a zero-width space from a
    // paste), so the saved URL would open a different page than the one shown.
    guard
      !trimmed.unicodeScalars.contains(where: {
        $0.properties.isWhitespace || [.control, .format].contains($0.properties.generalCategory)
      })
    else { return nil }
    // Only a leading scheme counts: "example.com/?next=http://x" is still bare.
    let isBare = trimmed.prefixMatch(of: /[a-z][a-z0-9+.-]*:\/\//.ignoresCase()) == nil
    // The lenient parse turns an internationalised host into punycode (bücher.de).
    guard let url = URL(string: isBare ? "https://\(trimmed)" : trimmed),
      let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
      let encodedHost = URLComponents(url: url, resolvingAgainstBaseURL: false)?.encodedHost,
      let host = url.host(percentEncoded: false)?.lowercased(),
      // A saved password would show in the hub and the file. With https:// put in front,
      // "mailto:a@b.com" reads as user info too.
      url.user() == nil, url.password() == nil
    else { return nil }
    // The parser reads an empty or overflowing port ("example.com:") as no port. With user info
    // refused, the host starts right after the scheme.
    let afterHost = url.absoluteString.dropFirst(scheme.count + 3 + encodedHost.count)
      .prefix { !"/?#".contains($0) }
    guard afterHost.isEmpty || (1...65535).contains(url.port ?? 0) else { return nil }
    // The parser takes anything between brackets as the host, unchecked.
    if encodedHost.hasPrefix("[") { return IPv6Address(host) == nil ? nil : url }
    // A trailing dot marks a fully qualified name: "example.com." is example.com.
    let name = host.hasSuffix(".") ? host.dropLast() : Substring(host)
    if name == "localhost" { return url }
    let labels = name.split(separator: ".", omittingEmptySubsequences: false)
    if labels.allSatisfy({ $0.allSatisfy(\.isNumber) }) {
      return labels.count == 4 && labels.allSatisfy { UInt8($0) != nil } ? url : nil
    }
    // Dotted labels of letters, digits and inner hyphens, ending in a name: this refuses ".",
    // "example..com" and "-.-". A one-word intranet host ("http://wiki") needs its scheme.
    guard labels.count > 1 || !isBare,
      labels.allSatisfy({ $0.wholeMatch(of: /[a-z0-9]([a-z0-9-]*[a-z0-9])?/) != nil }),
      labels.last!.contains(where: \.isLetter)
    else { return nil }
    return url
  }
}

extension Workspace {
  // An unknown browser or a malformed hotkey (from a newer build, or a hand edit) costs only that
  // workspace its profile or hotkey: throwing would set the whole file aside.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    icon = try container.decode(String.self, forKey: .icon)
    items = try container.decode([Item].self, forKey: .items)
    browserProfile = try? container.decodeIfPresent(BrowserTarget.self, forKey: .browserProfile)
    hotkey = try? container.decodeIfPresent(Hotkey.self, forKey: .hotkey)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, icon, items, browserProfile, hotkey
  }

  // A cleared hotkey is saved as null, not left out: a missing one gets a default on load.
  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(icon, forKey: .icon)
    try container.encode(items, forKey: .items)
    try container.encodeIfPresent(browserProfile, forKey: .browserProfile)
    try container.encode(hotkey, forKey: .hotkey)
  }

  /// Decodes the workspaces file. A workspace saved before hotkeys existed gets the first free
  /// default, in sidebar order; one saved with its hotkey cleared keeps none.
  static func decodeFile(_ data: Data) throws -> [Workspace] {
    var workspaces = try JSONDecoder().decode([Workspace].self, from: data)
    let saved = try JSONDecoder().decode([HotkeyPresence].self, from: data)
    for (index, presence) in zip(workspaces.indices, saved) where !presence.isSaved {
      workspaces[index].hotkey = Hotkey.firstFreeDefault(among: workspaces)
    }
    return workspaces
  }

  private struct HotkeyPresence: Decodable {
    let isSaved: Bool

    init(from decoder: any Decoder) throws {
      isSaved = try decoder.container(keyedBy: CodingKeys.self).contains(.hotkey)
    }
  }
}

/// The browser a workspace opens its tabs in. Safari has no profiles Slashie can open.
enum BrowserTarget: Hashable {
  case chromium(ChromiumBrowser, profileDirectory: String)
  case safari

  static let safariBundleIdentifier = "com.apple.Safari"
}

// Saved as `{"browser": "<bundle id>", "profileDirectory": "Profile 2"}`, Safari without the
// directory: the bundle id stays stable where a display name could change.
extension BrowserTarget: Codable {
  private enum CodingKeys: String, CodingKey { case browser, profileDirectory }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let bundleIdentifier = try container.decode(String.self, forKey: .browser)
    if bundleIdentifier == Self.safariBundleIdentifier {
      self = .safari
    } else if let browser = ChromiumBrowser.allCases.first(where: {
      $0.bundleIdentifier == bundleIdentifier
    }) {
      self = .chromium(
        browser, profileDirectory: try container.decode(String.self, forKey: .profileDirectory))
    } else {
      throw DecodingError.dataCorruptedError(
        forKey: .browser, in: container, debugDescription: "Unknown browser \(bundleIdentifier)")
    }
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .chromium(let browser, let profileDirectory):
      try container.encode(browser.bundleIdentifier, forKey: .browser)
      try container.encode(profileDirectory, forKey: .profileDirectory)
    case .safari:
      try container.encode(Self.safariBundleIdentifier, forKey: .browser)
    }
  }
}

// The file format other tickets read: `{"type": "app", "app": {...}}`, not Swift's
// synthesized `{"app": {"_0": {...}}}`.
extension Item.Kind: Codable {
  private enum CodingKeys: String, CodingKey { case type, app, tab }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    switch try container.decode(String.self, forKey: .type) {
    case "app": self = .app(try container.decode(AppItem.self, forKey: .app))
    case "tab": self = .tab(try container.decode(TabItem.self, forKey: .tab))
    case let other:
      throw DecodingError.dataCorruptedError(
        forKey: .type, in: container, debugDescription: "Unknown item type \(other)")
    }
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .app(let app):
      try container.encode("app", forKey: .type)
      try container.encode(app, forKey: .app)
    case .tab(let tab):
      try container.encode("tab", forKey: .type)
      try container.encode(tab, forKey: .tab)
    }
  }
}
