import Foundation
import Testing

@testable import Switchboard

private func fixture(_ name: String) throws -> Data {
  try Data(
    contentsOf: URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "Fixtures/\(name).json"))
}

@Test func parsesSignedInProfile() throws {
  let profiles = try LocalState.profiles(from: fixture("local-state-normal"))

  #expect(
    profiles == [BrowserProfile(directory: "Default", name: "Work", account: "avery@example.com")])
}

@Test func parsesSeveralProfilesInDirectoryOrderWithoutEmptyAccounts() throws {
  let profiles = try LocalState.profiles(from: fixture("local-state-several"))

  #expect(
    profiles == [
      BrowserProfile(directory: "Default", name: "Personal", account: nil),
      BrowserProfile(directory: "Profile 2", name: "Acme Ops", account: "ops@acme.example.com"),
      BrowserProfile(directory: "Profile 10", name: "Side Project", account: "builder@example.com"),
    ])
}

@Test func rejectsMalformedLocalState() throws {
  let data = try fixture("local-state-malformed")

  #expect(throws: DecodingError.self) { try LocalState.profiles(from: data) }
}

@Test func skipsMissingLocalState() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  #expect(LocalState.profiles(at: folder.appending(path: "Local State")) == nil)
}

@Test func reportsLocalStateInAFolderThatCannotBeOpened() throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  try fixture("local-state-normal").write(to: folder.appending(path: "Local State"))
  try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder.path)
  defer {
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
    try? FileManager.default.removeItem(at: folder)
  }

  let result = try #require(LocalState.profiles(at: folder.appending(path: "Local State")))

  #expect(throws: CocoaError.self) { try result.get() }
}
