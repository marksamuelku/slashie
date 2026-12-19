import Foundation
import SQLite3
import Testing

@testable import Slashie

/// A `Favicons` database with Chromium's schema: `example.com/` has a 16 px and a 32 px bitmap,
/// `docs.example.com/guide` a 64 px one and an empty one. `example.com/a?x=1|2` shares the first
/// icon, `example.com/b?x=1%7C2` the second. `example.com/c?x=1|2` and `example.com/c?x=1%7C2` have
/// rows of their own, for the first icon and the second, as do `example.com/d?x=a%20b|c` and
/// `example.com/d?x=a%20b%7Cc`, as do `dev_box.example.com/q?x=1|2` and
/// `dev_box.example.com/q?x=1%7C2`. `example.com/e?x=1%7c2` and `dev_box.example.com/` have the
/// first.
private func makeDatabase() throws -> URL {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let url = folder.appending(path: "Favicons")
  var db: OpaquePointer?
  defer { sqlite3_close(db) }
  try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
  let sql = """
    CREATE TABLE icon_mapping(id INTEGER PRIMARY KEY, page_url LONGVARCHAR NOT NULL,
      icon_id INTEGER, page_url_type INTEGER DEFAULT 0);
    CREATE TABLE favicons(id INTEGER PRIMARY KEY, url LONGVARCHAR NOT NULL,
      icon_type INTEGER DEFAULT 1);
    CREATE TABLE favicon_bitmaps(id INTEGER PRIMARY KEY, icon_id INTEGER NOT NULL,
      last_updated INTEGER DEFAULT 0, image_data BLOB, width INTEGER DEFAULT 0,
      height INTEGER DEFAULT 0, last_requested INTEGER DEFAULT 0);
    INSERT INTO favicons(id, url) VALUES (1, 'https://example.com/favicon.ico'),
      (2, 'https://docs.example.com/icon.png');
    INSERT INTO icon_mapping(page_url, icon_id) VALUES ('https://example.com/', 1),
      ('https://docs.example.com/guide', 2), ('https://example.com/a?x=1|2', 1),
      ('https://example.com/b?x=1%7C2', 2), ('https://example.com/c?x=1|2', 1),
      ('https://example.com/c?x=1%7C2', 2), ('https://example.com/d?x=a%20b|c', 1),
      ('https://example.com/d?x=a%20b%7Cc', 2), ('https://example.com/e?x=1%7c2', 1),
      ('https://dev_box.example.com/', 1), ('https://dev_box.example.com/q?x=1|2', 1),
      ('https://dev_box.example.com/q?x=1%7C2', 2);
    INSERT INTO favicon_bitmaps(icon_id, image_data, width) VALUES (1, X'16', 16), (1, X'32', 32),
      (2, X'64', 64), (2, X'', 32);
    """
  try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
  return url
}

@Test func readsTheBitmapNearest32PixelsForEachKnownPage() async throws {
  let database = try makeDatabase()

  let images = await Favicons.read(
    ["https://example.com/", "https://docs.example.com/guide", "https://other.example/"],
    from: database)

  #expect(
    images == [
      "https://example.com/": Data([0x32]),
      // Its 32 px row has no image data.
      "https://docs.example.com/guide": Data([0x64]),
    ])
}

@Test func matchesAPageAsChromiumStoresIt() async throws {
  let database = try makeDatabase()

  let images = await Favicons.read(
    ["https://EXAMPLE.com", "https://example.com:443", "https://example.com/a?x=1|2"],
    from: database)

  #expect(
    images == [
      "https://EXAMPLE.com": Data([0x32]), "https://example.com:443": Data([0x32]),
      "https://example.com/a?x=1|2": Data([0x32]),
    ])
}

@Test func matchesASavedTabWhoseQueryChromiumKeepsUnescaped() async throws {
  let database = try makeDatabase()
  // Saving escapes the pipe that Chromium stores as it is.
  let saved = try #require(TabItem.validatedURL("https://EXAMPLE.com:443/a?x=1|2")).absoluteString
  // Typed escaped, the page is another one, which Chromium stores escaped.
  let escaped = try #require(TabItem.validatedURL("https://EXAMPLE.com/b?x=1%7C2")).absoluteString

  let images = await Favicons.read([saved, escaped], from: database)

  #expect(images == [saved: Data([0x32]), escaped: Data([0x64])])
}

@Test func matchesAnEscapeInTheCaseChromiumKeeps() async throws {
  let database = try makeDatabase()

  let images = await Favicons.read(["https://EXAMPLE.com/e?x=1%7c2"], from: database)

  #expect(images == ["https://EXAMPLE.com/e?x=1%7c2": Data([0x32])])
}

@Test func matchesAHandEditedAddressThatSavingRefuses() async throws {
  let database = try makeDatabase()
  // Saving refuses the underscore in the host; a hand-edited workspaces.json can still hold it.
  let page = "https://dev_box.example.com"

  let images = await Favicons.read([page], from: database)

  #expect(images == [page: Data([0x32])])
}

@Test func prefersTheRowOfThePageARefusedAddressOpens() async throws {
  let database = try makeDatabase()
  // An open tab, as the browser shows it.
  let captured = "https://dev_box.example.com/q?x=1|2"
  // A hand-edited tab, as loading the file escapes it.
  let saved = "https://dev_box.example.com/q?x=1%7C2"
  // No row holds these as given: Chromium stores the host in lowercase and drops the port.
  let capitalised = "https://DEV_BOX.example.com/q?x=1%7C2"
  let withPort = "https://dev_box.example.com:443/q?x=1%7C2"

  let images = await Favicons.read([captured, saved, capitalised, withPort], from: database)

  #expect(
    images == [
      captured: Data([0x32]), saved: Data([0x64]), capitalised: Data([0x64]),
      withPort: Data([0x64]),
    ])
}

@Test func prefersTheRowOfThePageASavedTabOpens() async throws {
  let database = try makeDatabase()
  let captured = "https://example.com/c?x=1|2"
  let saved = try #require(TabItem.validatedURL(captured)).absoluteString
  // Beside a `|`, a lenient parse would escape the `%20` again.
  let capturedWithEscape = "https://example.com/d?x=a%20b|c"

  let images = await Favicons.read([captured, saved, capturedWithEscape], from: database)

  // The `|` row's 32 px bitmap is nearer 32 px, but the tab opens the `%7C` page.
  #expect(
    images == [captured: Data([0x64]), saved: Data([0x64]), capturedWithEscape: Data([0x64])])
}

@Test func readsNothingFromAMissingOrNonDatabaseFile() async throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let text = folder.appending(path: "Favicons")
  try Data("not a database".utf8).write(to: text)

  #expect(await Favicons.read(["https://example.com/"], from: text).isEmpty)
  #expect(
    await Favicons.read(["https://example.com/"], from: folder.appending(path: "Missing")).isEmpty
  )
}
