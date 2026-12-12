import Foundation
import Testing

@testable import Slashie

@MainActor struct AppSettingsTests {
  let file = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString).appending(path: "settings.json")

  private func write(_ text: String) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
  }

  @Test func `with no file every setting takes its default, and loading writes nothing`() {
    let settings = AppSettings(fileURL: file)

    #expect(!settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.switchBehavior == .keep)
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  @Test func `a change saves and loads in new settings, keeping the others`() {
    AppSettings(fileURL: file).switchBehavior = .hide
    AppSettings(fileURL: file).showsActiveWorkspaceInMenuBar = true

    let settings = AppSettings(fileURL: file)
    #expect(settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.switchBehavior == .hide)
  }

  @Test(arguments: [
    #"{}"#,
    #"{"showsActiveWorkspaceInMenuBar": "yes", "switchBehavior": "minimize"}"#,
  ])
  func `a missing key or a bad value takes its default and keeps the file`(text: String) throws {
    try write(text)

    let settings = AppSettings(fileURL: file)

    #expect(!settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.switchBehavior == .keep)
    #expect(try String(contentsOf: file, encoding: .utf8) == text)
  }

  @Test(arguments: ["not json", "[]"])
  func `a file that isn't a JSON object is kept aside and never overwritten`(text: String) throws {
    try write(text)

    let settings = AppSettings(fileURL: file)
    settings.showsActiveWorkspaceInMenuBar = true

    let folder = file.deletingLastPathComponent()
    let aside = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasPrefix("settings-unreadable-") }
    #expect(aside.count == 1)
    #expect(
      try String(contentsOf: folder.appending(path: try #require(aside.first)), encoding: .utf8)
        == text)
    #expect(AppSettings(fileURL: file).showsActiveWorkspaceInMenuBar)
  }

  @Test func `a test run keeps off the real file`() {
    #expect(!AppSettings.defaultFileURL.path.hasPrefix(URL.applicationSupportDirectory.path))
  }
}
