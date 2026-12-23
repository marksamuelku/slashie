import Foundation

/// How a name matches typed text, the best way first: the order the menu bar popover and the quick
/// switcher list their matches in, so that the same text finds the same workspace in both.
enum NameMatch: Int, Comparable {
  case fullName, fullNameIgnoringAccents, prefix, wordStart, substring

  /// Ignores case throughout, and accents in all but the first way. Nil for no match. Spaces around
  /// `query` don't count.
  init?(_ name: String, _ query: String) {
    let name = name.oneLine
    let query = query.oneLine
    if name.compare(query, options: .caseInsensitive) == .orderedSame {
      self = .fullName
      return
    }
    let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    if name.compare(query, options: options) == .orderedSame {
      self = .fullNameIgnoringAccents
      return
    }
    var best: NameMatch?
    var start = name.startIndex
    while let found = name.range(of: query, options: options, range: start..<name.endIndex) {
      if found.lowerBound == name.startIndex {
        self = .prefix
        return
      }
      let before = name[name.index(before: found.lowerBound)]
      if !before.isLetter && !before.isNumber {
        self = .wordStart
        return
      }
      best = .substring
      start = name.index(after: found.lowerBound)
    }
    guard let best else { return nil }
    self = best
  }

  static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

  /// The items with a name matching `query`, the best match first, and equal ones in the order
  /// given. An item with several names ranks by its best. All of them for an empty query.
  static func ranked<Item>(_ items: [Item], _ query: String, names: (Item) -> [String]) -> [Item] {
    guard !query.oneLine.isEmpty else { return items }
    return items.enumerated()
      .compactMap { offset, item -> (match: NameMatch, offset: Int, item: Item)? in
        names(item).compactMap { NameMatch($0, query) }.min().map { ($0, offset, item) }
      }
      .sorted { ($0.match, $0.offset) < ($1.match, $1.offset) }
      .map(\.item)
  }
}
