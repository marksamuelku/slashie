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
