import SwiftUI

struct AppIcon: View {
  let url: URL
  let size: CGFloat

  var body: some View {
    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
      .resizable()
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

extension URL {
  /// A web URL as a person reads it: in Unicode, not punycode and %-escapes. An escape stays where
  /// decoding it would make the address read the same as another page's.
  var displayAddress: String {
    var shown = self
    // The formatter drops a path, query or fragment whose escapes aren't UTF-8 ("%aB"), so such
    // a part keeps every escape, shown as typed. Elsewhere two kinds stay: a "%25" before two hex
    // digits, or a valid "%25aB" would read the same as that raw "%aB"; and a reserved character
    // (RFC 3986), or "C%23" would read the same as "C#". "[" and "]" are reserved too, but the
    // parser always escapes them, so decoding them is safe.
    func escaped(_ part: String, decodes: Bool) -> String {
      decodes
        ? part.replacing(
          /%(?=25[0-9A-F]{2}|2[1346-9ABCF]|3[ABDF]|40)/.ignoresCase(), with: "%25")
        : part.replacing("%", with: "%25")
    }
    if var parts = URLComponents(url: self, resolvingAgainstBaseURL: false) {
      parts.percentEncodedPath = escaped(parts.percentEncodedPath, decodes: !parts.path.isEmpty)
      if let query = parts.percentEncodedQuery {
        parts.percentEncodedQuery = escaped(query, decodes: parts.query != nil)
      }
      if let fragment = parts.percentEncodedFragment {
        let decodes = parts.fragment != nil
        let kept = escaped(fragment, decodes: decodes)
        // The parser always escapes a "#" inside a fragment, so showing it plain is safe there.
        parts.percentEncodedFragment = decodes ? kept.replacing("%2523", with: "%23") : kept
      }
      shown = parts.url ?? self
    }
    let address = shown.formatted(.url.port(.always).query(.always).fragment(.always))
    // The formatter drops a path's last "/" when nothing follows it, but only an empty path is
    // the same page with or without it: "example.com/board/" is not "example.com/board".
    guard path() != "/", path().hasSuffix("/"), query() == nil, fragment() == nil else {
      return address
    }
    return address + "/"
  }

  /// A file's name, or a web URL's display address. Only `https://` is dropped, so an http
  /// address never reads the same as its https twin; `http://` shows in lowercase however it was
  /// typed.
  var displayName: String {
    isFileURL
      ? lastPathComponent
      : displayAddress.replacing(/^https?:\/\//.ignoresCase()) {
        $0.output.lowercased() == "https://" ? "" : "http://"
      }
  }
}

extension AppItem {
  /// Asks for apps with an open panel on /Applications, leaving out those in `existing`; empty
  /// when cancelled.
  @MainActor static func chooseFromApplications(excluding existing: [AppItem]) -> [AppItem] {
    let panel = NSOpenPanel()
    panel.directoryURL = URL(filePath: "/Applications")
    panel.allowedContentTypes = [.application]
    panel.allowsMultipleSelection = true
    panel.prompt = "Add"
    guard panel.runModal() == .OK else { return [] }
    return panel.urls.filter { url in !existing.contains { $0.url == url } }.map { url in
      // The localized name ("Zoom" for zoom.us.app); it carries ".app" when Finder shows
      // extensions.
      let name = FileManager.default.displayName(atPath: url.path)
      return AppItem(url: url, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name)
    }
  }
}
