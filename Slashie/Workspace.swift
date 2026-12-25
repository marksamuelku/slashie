import CoreText
import Foundation
import Network

struct Workspace: Codable, Identifiable, Hashable {
  var id = UUID()
  var name: String
  /// An SF Symbol name.
  var icon: String
  /// Colours the symbol only; nil is Default, the accent colour.
  var iconColor: IconColor?
  /// Never empty: a workspace always has at least one group.
  var groups = [LaunchGroup()]
  /// Where the tabs open; nil until one is chosen. Optional so files saved before it decode.
  var browserProfile: BrowserTarget?
  /// Opens the workspace from any app; nil when none is set or it was cleared.
  var hotkey: Hotkey?
  /// Overrides the Settings default; nil is Default, which follows it.
  var switchBehavior: SwitchBehavior?

  /// The SF Symbols a workspace can use, with the name VoiceOver reads for each.
  static let icons: [(symbol: String, label: String)] = [
    ("briefcase", "Briefcase"), ("building.2", "Building"), ("house", "House"),
    ("bed.double", "Bed"), ("cart", "Cart"), ("doc.text", "Document"), ("chart.bar", "Chart"),
    ("paintbrush", "Paintbrush"), ("hammer", "Hammer"), ("graduationcap", "Graduation Cap"),
    ("heart", "Heart"), ("star", "Star"),
  ]

  /// Every group's items, in group order.
  var items: [Item] { groups.flatMap(\.items) }
  var apps: [(item: Item, app: AppItem)] { groups.flatMap(\.apps) }
  var tabs: [(item: Item, tab: TabItem)] { groups.flatMap(\.tabs) }
  var canOpen: Bool { items.contains(where: \.isEnabled) }
  /// Has tabs to open and no browser profile to open them in.
  var needsBrowserProfile: Bool {
    browserProfile == nil && tabs.contains(where: \.item.isEnabled)
  }

  /// Changes the item with `id`, in whichever group holds it.
  mutating func updateItem(_ id: Item.ID, _ change: (inout Item) -> Void) {
    for group in groups.indices {
      if let index = groups[group].items.firstIndex(where: { $0.id == id }) {
        return change(&groups[group].items[index])
      }
    }
  }

  /// Changes the group with `id`, if there is one.
  mutating func updateGroup(_ id: LaunchGroup.ID, _ change: (inout LaunchGroup) -> Void) {
    guard let index = groups.firstIndex(where: { $0.id == id }) else { return }
    change(&groups[index])
  }

  mutating func add(_ items: [Item], to group: LaunchGroup.ID) {
    updateGroup(group) { $0.items += items }
  }

  /// Moves the item with `id` to the end of the group `target`; nothing when it is already there.
  mutating func moveItem(_ id: Item.ID, to target: LaunchGroup.ID) {
    guard let target = groups.firstIndex(where: { $0.id == target }) else { return }
    for source in groups.indices where source != target {
      if let index = groups[source].items.firstIndex(where: { $0.id == id }) {
        return groups[target].items.append(groups[source].items.remove(at: index))
      }
    }
  }

  /// Drops the item `id` on the tab row `target`: a tab from the same group takes the target's
  /// place, as a row dragged in a list does; anything else goes to the end of the target's group.
  mutating func dropItem(_ id: Item.ID, onTab target: Item.ID) {
    guard let group = groups.firstIndex(where: { $0.items.contains { $0.id == target } }) else {
      return
    }
    let tabs = groups[group].tabs.map(\.item.id)
    guard let from = tabs.firstIndex(of: id), let to = tabs.firstIndex(of: target) else {
      return moveItem(id, to: groups[group].id)
    }
    groups[group].moveTabs(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
  }

  /// "Group 2", "Group 3" and so on: the first number no group in this workspace uses.
  var nextGroupName: String {
    let names = Set(groups.map(\.name))
    return (2...).lazy.map { "Group \($0)" }.first { !names.contains($0) }!
  }

  /// Renames a group to `name` on one line and trimmed, or to the next free group name when
  /// nothing visible is left.
  mutating func renameGroup(_ id: LaunchGroup.ID, to name: String) {
    guard let index = groups.firstIndex(where: { $0.id == id }) else { return }
    // Cleared first, so the old name doesn't hold the number an empty name falls back to.
    groups[index].name = ""
    groups[index].name =
      switch Self.validatedName(name, excluding: nil, among: []) {
      case .success(let name): name
      case .failure: nextGroupName
      }
  }

  /// Adds an empty group at the end and returns its id.
  mutating func addGroup() -> LaunchGroup.ID {
    let group = LaunchGroup(name: nextGroupName)
    groups.append(group)
    return group.id
  }

  /// The group that takes a deleted group's items: the one above, or for the first, the one below.
  func heir(of id: LaunchGroup.ID) -> LaunchGroup? {
    guard let index = groups.firstIndex(where: { $0.id == id }), groups.count > 1 else {
      return nil
    }
    return groups[index == 0 ? 1 : index - 1]
  }

  /// Deletes a group, moving its items to the end of the group above, or to the start of the
  /// group below for the first. The last group left loses its target display: with no group
  /// header, nothing would show or change it.
  mutating func deleteGroup(_ id: LaunchGroup.ID) {
    guard let index = groups.firstIndex(where: { $0.id == id }), groups.count > 1 else { return }
    let items = groups.remove(at: index).items
    if index == 0 {
      groups[0].items.insert(contentsOf: items, at: 0)
    } else {
      groups[index - 1].items += items
    }
    if groups.count == 1 { groups[0].display = nil }
  }

  /// Swaps a group with the one `offset` places away; past either end nothing moves.
  mutating func moveGroup(_ id: LaunchGroup.ID, by offset: Int) {
    guard let index = groups.firstIndex(where: { $0.id == id }),
      groups.indices.contains(index + offset)
    else { return }
    groups.swapAt(index, index + offset)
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
    var copy = Workspace(
      name: copyName, icon: icon, iconColor: iconColor, groups: groups,
      browserProfile: browserProfile, switchBehavior: switchBehavior)
    for group in copy.groups.indices {
      copy.groups[group].id = UUID()
      for index in copy.groups[group].items.indices { copy.groups[group].items[index].id = UUID() }
    }
    return copy
  }

  /// The name on one line and trimmed, or the message to show under the field. A name with
  /// nothing visible (only bidi marks, zero-width spaces or a blank braille cell, say) counts as
  /// empty.
  static func validatedName(
    _ name: String, excluding id: Workspace.ID?, among existing: [Workspace]
  ) -> Result<String, NameError> {
    let trimmed = name.oneLine
    guard
      trimmed.unicodeScalars.contains(where: {
        !$0.properties.isWhitespace && !$0.properties.isDefaultIgnorableCodePoint
          && $0.properties.generalCategory != .control
          // Not default-ignorable, yet drawn blank: the interlinear annotation marks and the
          // blank braille cell. Other format characters (U+0600, U+13430) draw a glyph.
          && !(0xFFF9...0xFFFB).contains($0.value) && $0.value != 0x2800
      })
    else { return .failure(.empty) }
    let clashes = existing.contains {
      $0.id != id && $0.name.oneLine.compare(trimmed, options: .caseInsensitive) == .orderedSame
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

/// A named part of a workspace that opens on its own. Items nest inside it, so an item is in
/// exactly one group.
struct LaunchGroup: Codable, Identifiable, Hashable {
  var id = UUID()
  var name = "Main"
  /// Where the group's windows open; nil for any display.
  var display: TargetDisplay?
  var items: [Item] = []

  var canOpen: Bool { items.contains(where: \.isEnabled) }
  var apps: [(item: Item, app: AppItem)] {
    items.compactMap { if case .app(let app) = $0.kind { ($0, app) } else { nil } }
  }
  var tabs: [(item: Item, tab: TabItem)] {
    items.compactMap { if case .tab(let tab) = $0.kind { ($0, tab) } else { nil } }
  }

  /// Swaps an item with the one of its kind (app or tab) `offset` places away, as the editor lists
  /// apps and tabs apart; past either end nothing moves.
  mutating func moveItem(_ id: Item.ID, by offset: Int) {
    guard let index = items.firstIndex(where: { $0.id == id }) else { return }
    let isTab = { (item: Item) in if case .tab = item.kind { true } else { false } }
    let slots = items.indices.filter { isTab(items[$0]) == isTab(items[index]) }
    let position = slots.firstIndex(of: index)! + offset
    guard slots.indices.contains(position) else { return }
    items.swapAt(index, slots[position])
  }

  /// Reorders tabs among the positions tabs already hold, leaving apps where they are: the
  /// offsets count this group's tabs, as the editor lists them.
  mutating func moveTabs(fromOffsets source: IndexSet, toOffset destination: Int) {
    let slots = items.indices.filter { if case .tab = items[$0].kind { true } else { false } }
    var reordered = slots.map { items[$0] }
    reordered.move(fromOffsets: source, toOffset: destination)
    for (slot, tab) in zip(slots, reordered) { items[slot] = tab }
  }
}

struct TargetDisplay: Codable, Hashable {
  /// From `CGDisplayCreateUUIDFromDisplayID`.
  var id: UUID
  /// The display's name when it was picked, shown while it isn't connected.
  var name: String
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
  /// The front window's saved frame; nil until a layout is saved.
  var frame: WindowFrame?

  /// Appends a web URL unless `opens` already lists the same page (`URL.webPage`).
  /// Returns the URL already listed, as `opens` spells it, or nil when `url` was appended.
  mutating func addWebURL(_ url: URL) -> URL? {
    if let listed = opens.first(where: { $0.webPage == url.webPage }) { return listed }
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

/// An app's front window, in the top-left, y-down points Accessibility uses.
struct WindowFrame: Codable, Hashable {
  var display: TargetDisplay
  /// The display's full size when the frame was saved.
  var displaySize: Size
  /// The window's top-left corner, from the top-left corner of its display's full frame.
  var x: Double
  var y: Double
  var width: Double
  var height: Double

  /// Not `CGSize`, which saves as an array.
  struct Size: Codable, Hashable {
    var width: Double
    var height: Double
  }
}

extension URL {
  /// Equal for two URLs of one web page: `pageParts` with each escape's hex digits uppercased
  /// (`%7c` and `%7C` are one character); any other difference is another page.
  var webPage: URLComponents? {
    guard var parts = pageParts else { return nil }
    // Bytes, not a regex: a regex is built on every call, 20 times slower, and the capture sheet
    // compares every pair of open and saved tab on each render.
    func uppercasingEscapes(_ text: String) -> String {
      var bytes = Array(text.utf8)
      for i in bytes.indices.dropLast(2) where bytes[i] == UInt8(ascii: "%") {
        let digits = i + 1...i + 2
        guard bytes[digits].allSatisfy({ Character(UnicodeScalar($0)).isHexDigit }) else {
          continue
        }
        for j in digits where bytes[j] >= UInt8(ascii: "a") { bytes[j] -= 32 }
      }
      return String(decoding: bytes, as: UTF8.self)
    }
    parts.percentEncodedPath = uppercasingEscapes(parts.percentEncodedPath)
    parts.percentEncodedQuery = parts.percentEncodedQuery.map(uppercasingEscapes)
    parts.percentEncodedFragment = parts.percentEncodedFragment.map(uppercasingEscapes)
    return parts
  }

  /// The URL with an empty path made "/" (`example.com` and `example.com/` are one page), its
  /// scheme and host lowercased (`HTTPS://EXAMPLE.com`) and a host's trailing dot dropped
  /// (`example.com.`). Escapes keep their case, as Chromium stores them.
  var pageParts: URLComponents? {
    guard var parts = URLComponents(url: self, resolvingAgainstBaseURL: false) else { return nil }
    // Not `path`, which is also empty when its escapes are not UTF-8 ("%aB").
    if parts.percentEncodedPath.isEmpty { parts.percentEncodedPath = "/" }
    parts.scheme = parts.scheme?.lowercased()
    if let host = parts.encodedHost?.lowercased() {
      parts.encodedHost = host.hasSuffix(".") ? String(host.dropLast()) : host
    }
    return parts
  }
}

struct TabItem: Codable, Hashable {
  var title: String
  var url: URL

  /// The title on one line, each run of line breaks and the spaces or tabs around it made one
  /// space, so the tab row shows all of it. When nothing but whitespace is left, the site's address
  /// without its scheme, http or https (the row's address line already shows the scheme), made
  /// one line the same way: the address shows `%20` decoded, so it can end in a space.
  static func validatedTitle(_ text: String, for url: URL) -> String {
    let title = text.oneLine
    return title.isEmpty
      ? url.displayAddress.replacing(/^https?:\/\//.ignoresCase(), with: "").oneLine : title
  }

  /// An http(s) URL with a host; a bare `example.com/path` gets `https://`. A one-word host
  /// (`http://wiki`) is accepted only with its scheme typed. Whitespace is trimmed from the ends
  /// and refused inside, as are control and invisible characters, except those an emoji or a word
  /// needs. The host can't have symbols or punctuation that names don't, as many look like a "/".
  /// Characters a URL can't hold are percent-encoded; an escape already in the text (`%20`) is kept
  /// as it is.
  static func validatedURL(_ text: String) -> URL? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    // The parser percent-encodes whitespace and invisible characters (a zero-width space from a
    // paste), so the saved URL would open a different page than the one shown. The braille blank
    // and the object replacement character show as nothing, but Unicode doesn't class them so.
    func hidesCharacter(_ text: String) -> Bool {
      text.unicodeScalars.contains {
        $0.properties.isWhitespace || $0.properties.isDefaultIgnorableCodePoint
          || [.control, .format].contains($0.properties.generalCategory)
          || ["\u{2800}", "\u{FFFC}"].contains($0)
      }
    }
    guard !hidesCharacter(trimmed) || !hidesCharacter(removingShownJoiners(from: trimmed)) else {
      return nil
    }
    // Only a leading scheme counts: "example.com/?next=http://x" is still bare.
    let isBare = trimmed.prefixMatch(of: /[a-z][a-z0-9+.-]*:\/\//.ignoresCase()) == nil
    let full = isBare ? "https://\(trimmed)" : trimmed
    // The lenient parse escapes every "%" once anything after the host needs escaping, so a
    // "|" beside "%20" would save "%2520". Escaping that part first leaves it nothing to do; the
    // host stays raw for the parser to turn into punycode (bücher.de) or read as IPv6.
    // Scalars, not characters: a combining accent after "/", "#" or "%" joins it into one
    // character, which would hide the delimiter.
    let scalars = full.unicodeScalars
    let afterScheme = scalars.firstRange(of: "://".unicodeScalars)!.upperBound
    let pathStart =
      scalars[afterScheme...].firstIndex { "/?#".unicodeScalars.contains($0) } ?? scalars.endIndex
    // "example.com⁄.evil.com" looks like a page on example.com, but the parser takes the "⁄" as part
    // of a name on evil.com. More symbols look like a delimiter than a list can keep up with, so
    // this refuses all symbols and punctuation but emoji, the marks RFC 5892 lets a name have ("·"),
    // and the East Asian forms of "-", "." and "・". Letters that look like a slash ("ノ") stay.
    let typedHost = String(scalars[afterScheme..<pathStart])
    // ASCII never matches the regex, and building it on every call slowed down the capture sheet,
    // which validates every open tab on each render.
    if !typedHost.utf8.allSatisfy({ $0 < 0x80 }) {
      let notInNames =
        #/
        [[\p{S}\p{P}]--\p{ASCII}--\p{Emoji}
          --[\x{B7}\x{375}\x{5F3}\x{5F4}\x{6FD}\x{6FE}\x{F0B}\x{30FB}]
          --[\x{3002}\x{FF0D}\x{FF0E}\x{FF61}\x{FF65}]]
        /#.matchingSemantics(.unicodeScalar)
      // The parser spells some characters out ("½" as "1⁄2"), which can put a symbol in the host.
      guard
        !(typedHost + typedHost.precomposedStringWithCompatibilityMapping).contains(notInNames)
      else { return nil }
    }
    let escaped = scalars[pathStart...]
      .split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
      .map {
        String($0).replacing(/%(?![0-9A-Fa-f]{2})/.matchingSemantics(.unicodeScalar), with: "%25")
          .addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed.union(["%"]))!
      }
    guard let url = URL(string: String(scalars[..<pathStart]) + escaped.joined(separator: "#")),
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

  /// Takes out the invisible characters that change what shows: the ones in an emoji, and a
  /// zero-width non-joiner that keeps two letters from joining. One that changes nothing stays.
  private static func removingShownJoiners(from text: String) -> String {
    // Keycaps, the flags of England, Scotland and Wales (a black flag and hidden letters), and
    // joined emoji.
    let emoji =
      #/
      [0-9\#*] \x{FE0F} \x{20E3}
      | \x{1F3F4} \x{E0067} \x{E0062}
        (?: \x{E0065} \x{E006E} \x{E0067} | \x{E0073} \x{E0063} \x{E0074}
          | \x{E0077} \x{E006C} \x{E0073} ) \x{E007F}
      | [\p{Emoji}--\p{ASCII}--[\x{1F1E6}-\x{1F1FF}]] \x{FE0F}? \p{Emoji_Modifier}?
        (?: \x{200D} [\p{Emoji}--\p{ASCII}--[\x{1F1E6}-\x{1F1FF}]] \x{FE0F}? \p{Emoji_Modifier}? )*
      /#.matchingSemantics(.unicodeScalar)
    let nonJoiner = /\x{200C}(?=\p{L})/.matchingSemantics(.unicodeScalar)
    // An Arabic-script letter that connects to the next one, or an Indic vowel killer. Fonts also
    // draw other letters differently at a non-joiner, by too little to see. Swift's own regex
    // doesn't know joining types.
    let joinsNext = #"([\p{Joining_Type=Dual_Joining}&&\p{Arabic}]\p{M}*|\p{ccc=Virama})$"#
    return
      text
      // Before the emoji: taking one out would put the letters around it side by side.
      .replacing(nonJoiner) {
        // Letters further off can change how these two are drawn. All of a long address would take
        // seconds to lay out once per non-joiner.
        let before = text[..<$0.range.lowerBound].suffix(32)
        let after = text[$0.range.upperBound...].prefix(32)
        return before.range(of: joinsNext, options: .regularExpression) != nil
          && glyphs(before + "\u{200C}" + after) != glyphs(before + after) ? "" : $0.output
      }
      .replacing(emoji) {
        $0.output.unicodeScalars.contains("\u{200D}") && !isOnePicture($0.output) ? $0.output : ""
      }
  }

  /// Whether these joined emoji show as one, as wide as any other. Two that don't join show side by
  /// side, as they do without the joiner.
  private static func isOnePicture(_ emoji: Substring) -> Bool {
    func width(_ text: Substring) -> Double {
      CTLineGetTypographicBounds(line(text), nil, nil, nil)
    }
    return width(emoji) == width("👍")
  }

  /// What the text is drawn with, less a non-joiner's own blank glyph.
  private static func glyphs(_ text: Substring) -> [CGGlyph] {
    let characters = Array(text.utf16)
    return (CTLineGetGlyphRuns(line(text)) as! [CTRun]).flatMap { run in
      let count = CTRunGetGlyphCount(run)
      var glyphs = [CGGlyph](repeating: 0, count: count)
      var indices = [CFIndex](repeating: 0, count: count)
      CTRunGetGlyphs(run, CFRange(), &glyphs)
      CTRunGetStringIndices(run, CFRange(), &indices)
      return zip(glyphs, indices).filter { characters[$0.1] != 0x200C }.map(\.0)
    }
  }

  /// In the system font, which rows use: the emoji font also joins two emoji that rows draw as
  /// plain symbols (⛹ and ♂).
  private static func line(_ text: Substring) -> CTLine {
    let font = CTFontCreateUIFontForLanguage(.system, 13, nil)!
    return CTLineCreateWithAttributedString(
      NSAttributedString(
        string: String(text), attributes: [.init(kCTFontAttributeName as String): font]))
  }
}

extension Workspace {
  // An unknown icon colour or browser, a malformed hotkey or an unknown switch behavior (from a
  // newer build, or a hand edit) costs only that workspace that value: throwing would set the whole file aside.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    icon = try container.decode(String.self, forKey: .icon)
    iconColor = try? container.decodeIfPresent(IconColor.self, forKey: .iconColor)
    let groups = try container.decode([LaunchGroup].self, forKey: .groups)
    self.groups = groups.isEmpty ? [LaunchGroup()] : groups
    browserProfile = try? container.decodeIfPresent(BrowserTarget.self, forKey: .browserProfile)
    hotkey = try? container.decodeIfPresent(Hotkey.self, forKey: .hotkey)
    switchBehavior = try? container.decodeIfPresent(SwitchBehavior.self, forKey: .switchBehavior)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, icon, iconColor, groups, browserProfile, hotkey, switchBehavior
  }

  // A cleared hotkey is saved as null, not left out: builds up to v0.1.4 give a missing one a
  // default on load.
  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(icon, forKey: .icon)
    try container.encodeIfPresent(iconColor, forKey: .iconColor)
    try container.encode(groups, forKey: .groups)
    try container.encodeIfPresent(browserProfile, forKey: .browserProfile)
    try container.encode(hotkey, forKey: .hotkey)
    try container.encodeIfPresent(switchBehavior, forKey: .switchBehavior)
  }
}

extension LaunchGroup {
  // A display from a newer build or a hand edit costs only this group its target.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    display = try? container.decodeIfPresent(TargetDisplay.self, forKey: .display)
    items = try container.decode([Item].self, forKey: .items)
  }

  private enum CodingKeys: String, CodingKey { case id, name, display, items }
}

extension AppItem {
  // A frame from a newer build or a hand edit costs only this app its saved position.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    url = try container.decode(URL.self, forKey: .url)
    name = try container.decode(String.self, forKey: .name)
    opens = try container.decode([URL].self, forKey: .opens)
    note = try container.decode(String.self, forKey: .note)
    frame = try? container.decodeIfPresent(WindowFrame.self, forKey: .frame)
  }

  private enum CodingKeys: String, CodingKey { case url, name, opens, note, frame }
}

/// The browser a workspace opens its tabs in. Safari has no profiles Slashie can open.
enum BrowserTarget: Hashable {
  case chromium(ChromiumBrowser, profileDirectory: String)
  case safari

  static let safariBundleIdentifier = "com.apple.Safari"

  var bundleIdentifier: String {
    switch self {
    case .chromium(let browser, _): browser.bundleIdentifier
    case .safari: Self.safariBundleIdentifier
    }
  }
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
    try container.encode(bundleIdentifier, forKey: .browser)
    if case .chromium(_, let profileDirectory) = self {
      try container.encode(profileDirectory, forKey: .profileDirectory)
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

extension String {
  /// Each run of line or paragraph breaks and the spaces or tabs around it made one space, and
  /// the ends trimmed: a break would split the line it shows on, and ends a bidi isolate.
  var oneLine: String {
    // Split and trim, not a regex: a regex retries from every space in a long run (quadratic),
    // and it matches a space with a combining mark as one space, which drops the mark.
    split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }
}
