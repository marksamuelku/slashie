import SQLite3
import SwiftUI
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "favicons")

/// The tabs whose favicons a list shows, and the profile they open in.
struct FaviconRequest: Hashable {
  var profile: BrowserTarget?
  var pages: [String]
}

/// Tab favicons, read from the Chromium profile's own `Favicons` database: Slashie never fetches
/// one from the web (`docs/decisions/0016-favicons-from-the-browser.md`).
enum Favicons {
  /// The favicon of each requested page the profile has one for, keyed by the page as given.
  /// Empty for Safari and for no profile, which have no database Slashie reads.
  @MainActor static func images(for request: FaviconRequest) async -> [String: NSImage] {
    guard case .chromium(let browser, let directory) = request.profile else { return [:] }
    let database = browser.localState.deletingLastPathComponent()
      .appending(path: "\(directory)/Favicons")
    return await read(request.pages, from: database).compactMapValues(NSImage.init(data:))
  }

  /// The image data of each page's bitmap nearest 32 px, read from a copy of `database`, since
  /// the browser keeps its own file under an exclusive lock. A page matches as given, or as
  /// Chromium stores it: an empty path is "/", the host in lowercase, no default port, and the
  /// query's `[\]^`{|}` unescaped or as given. The row of the page the tab opens wins over the
  /// other spellings: its saved spelling, with the query escaped, or when saving refuses it, the
  /// page as given, then with the query escaped. Empty when the database can't be read; a missing
  /// file and a refusal for want of Full Disk Access are expected, and not logged.
  @concurrent static func read(_ pages: [String], from database: URL) async -> [String: Data] {
    let folder = URL.temporaryDirectory.appending(path: "favicons-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let copy = folder.appending(path: "Favicons")
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: database, to: copy)
    } catch CocoaError.fileReadNoSuchFile {
      return [:]
    } catch {
      if ((error as? CocoaError)?.underlying as? POSIXError)?.code != .EPERM {
        log.error(
          "Couldn’t copy \(database.path, privacy: .public): \(String(describing: error), privacy: .public)"
        )
      }
      return [:]
    }
    // A journal beside the file is a write the browser hadn't finished: SQLite rolls the copy
    // back with it on the first read, which needs the copy opened for writing.
    try? FileManager.default.copyItem(
      at: database.deletingLastPathComponent().appending(path: "Favicons-journal"),
      to: folder.appending(path: "Favicons-journal"))

    var db: OpaquePointer?
    defer { sqlite3_close(db) }
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_open_v2(copy.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
      sqlite3_prepare_v2(
        db,
        """
        SELECT b.image_data FROM icon_mapping m JOIN favicon_bitmaps b ON b.icon_id = m.icon_id
        WHERE m.page_url IN (?1, ?2, ?3) AND length(b.image_data) > 0
        ORDER BY m.page_url != ?4, m.page_url != ?2, abs(b.width - 32) LIMIT 1
        """, -1, &statement, nil) == SQLITE_OK
    else {
      log.error(
        "Couldn’t read \(database.path, privacy: .public): \(String(cString: sqlite3_errmsg(db)), privacy: .public)"
      )
      return [:]
    }
    var images: [String: Data] = [:]
    for page in Set(pages) {
      sqlite3_reset(statement)
      // SQLITE_TRANSIENT: SQLite copies the text, which Swift frees once the call returns.
      let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
      sqlite3_bind_text(statement, 1, page, -1, transient)
      let saved = stored(page)
      sqlite3_bind_text(statement, 2, saved, -1, transient)
      sqlite3_bind_text(statement, 3, stored(page, unescapingQuery: true), -1, transient)
      let opened = TabItem.validatedURL(page) == nil ? page : saved
      sqlite3_bind_text(statement, 4, opened, -1, transient)
      switch sqlite3_step(statement) {
      case SQLITE_ROW:
        images[page] = Data(
          bytes: sqlite3_column_blob(statement, 0)!, count: Int(sqlite3_column_bytes(statement, 0)))
      case SQLITE_DONE:
        continue
      default:
        log.error(
          "Couldn’t read \(database.path, privacy: .public): \(String(cString: sqlite3_errmsg(db)), privacy: .public)"
        )
        return images
      }
    }
    return images
  }

  /// `URL.pageParts` without the scheme's default port, which Chromium drops and `pageParts` keeps.
  /// The page is parsed as saving parses it, so a captured address gets its saved spelling: a
  /// lenient parse escapes the `%20` beside a `|` again. An address saving refuses
  /// (`dev_box.example.com`, in a hand-edited file or an open tab) gets the lenient parse.
  /// `unescapingQuery` restores the query characters `URL` escapes and Chromium keeps, as the URL
  /// Standard's query percent-encode set leaves them: a saved tab's `?a|b` is `?a%7Cb`. They stay
  /// escaped in another candidate, since a page typed with `%7C` is another page.
  private static func stored(_ page: String, unescapingQuery: Bool = false) -> String {
    guard var parts = (TabItem.validatedURL(page) ?? URL(string: page))?.pageParts else {
      return page
    }
    if parts.port == ["http": 80, "https": 443][parts.scheme ?? ""] { parts.port = nil }
    guard let string = parts.string else { return page }
    guard unescapingQuery, let query = parts.rangeOfQuery else { return string }
    return string.replacing(/%(5B|5C|5D|5E|60|7B|7C|7D)/, subrange: query) {
      String(UnicodeScalar(UInt8($0.1, radix: 16)!))
    }
  }
}

extension View {
  /// Reads the favicons of `request` into `favicons`, and again whenever it changes.
  func loadingFavicons(_ request: FaviconRequest, into favicons: Binding<[String: NSImage]>)
    -> some View
  {
    task(id: request) {
      let images = await Favicons.images(for: request)
      // A read for an earlier request can finish after a newer one: the newer one's wins.
      if !Task.isCancelled { favicons.wrappedValue = images }
    }
  }
}

/// A tab row's favicon at 16 pt, or the `globe` symbol when there is none.
struct FaviconImage: View {
  let image: NSImage?

  var body: some View {
    if let image {
      Image(nsImage: image)
        .resizable()
        .frame(width: 16, height: 16)
        // In a baseline row, centred on the text's capitals as the symbol is.
        .alignmentGuide(.firstTextBaseline) { $0.height - 3 }
    } else {
      Image(systemName: "globe").foregroundStyle(.secondaryText)
    }
  }
}
