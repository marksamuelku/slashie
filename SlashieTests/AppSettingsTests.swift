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
    let settings = AppSettings(fileURL: file, workspaces: [])

    #expect(!settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.showsInDock)
    #expect(settings.switchBehavior == .keep)
    #expect(settings.quickSwitcherHotkey == .quickSwitcherDefault)
    #expect(!settings.onboardingCompleted)
    #expect(settings.lastSeenVersion == nil)
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  @Test func `a change saves and loads in new settings, keeping the others`() {
    AppSettings(fileURL: file, workspaces: []).switchBehavior = .hide
    AppSettings(fileURL: file, workspaces: []).showsActiveWorkspaceInMenuBar = true
    AppSettings(fileURL: file, workspaces: []).showsInDock = false
    AppSettings(fileURL: file, workspaces: []).onboardingCompleted = true
    AppSettings(fileURL: file, workspaces: []).lastSeenVersion = "0.2.0"

    let settings = AppSettings(fileURL: file, workspaces: [])
    #expect(settings.showsActiveWorkspaceInMenuBar)
    #expect(!settings.showsInDock)
    #expect(settings.switchBehavior == .hide)
    #expect(settings.onboardingCompleted)
    #expect(settings.lastSeenVersion == "0.2.0")
  }

  @Test(arguments: [
    #"{}"#,
    #"{"showsActiveWorkspaceInMenuBar": "yes", "showsInDock": "no", "switchBehavior": "minimize", "quickSwitcherHotkey": 49, "onboardingCompleted": "yes", "lastSeenVersion": 7}"#,
  ])
  func `a missing key or a bad value takes its default and keeps the file`(text: String) throws {
    try write(text)

    let settings = AppSettings(fileURL: file, workspaces: [])

    #expect(!settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.showsInDock)
    #expect(settings.switchBehavior == .keep)
    #expect(settings.quickSwitcherHotkey == .quickSwitcherDefault)
    #expect(!settings.onboardingCompleted)
    #expect(settings.lastSeenVersion == nil)
    #expect(try String(contentsOf: file, encoding: .utf8) == text)
  }

  @Test func `a file from v0.1.1 keeps its values and shows Slashie in the Dock`() throws {
    try write(
      """
      {
        "lastSeenVersion" : "0.1.1",
        "onboardingCompleted" : true,
        "quickSwitcherHotkey" : null,
        "showsActiveWorkspaceInMenuBar" : true,
        "switchBehavior" : "hide"
      }
      """)

    let settings = AppSettings(fileURL: file, workspaces: [])

    #expect(settings.showsInDock)
    #expect(settings.showsActiveWorkspaceInMenuBar)
    #expect(settings.switchBehavior == .hide)
    #expect(settings.quickSwitcherHotkey == nil)
    #expect(settings.onboardingCompleted)
    #expect(settings.lastSeenVersion == "0.1.1")
  }

  @Test func `a rebound or cleared quick switcher hotkey survives a reload`() throws {
    let settings = AppSettings(fileURL: file, workspaces: [])
    settings.quickSwitcherHotkey = Hotkey.defaults[0]
    #expect(AppSettings(fileURL: file, workspaces: []).quickSwitcherHotkey == Hotkey.defaults[0])

    settings.quickSwitcherHotkey = nil

    #expect(AppSettings(fileURL: file, workspaces: []).quickSwitcherHotkey == nil)
    #expect(
      try String(contentsOf: file, encoding: .utf8).contains(#""quickSwitcherHotkey" : null"#))
  }

  // Every fallback to the default checks the workspaces: no file, no key, a value that can't be
  // decoded, a file that isn't a JSON object.
  @Test(arguments: [nil, #"{}"#, #"{"quickSwitcherHotkey": 49}"#, "not json"])
  func `a workspace already holding ⌃⌥Space keeps it and the switcher starts cleared`(
    text: String?
  ) throws {
    if let text { try write(text) }
    let workspace = Workspace(name: "Acme", icon: "briefcase", hotkey: .quickSwitcherDefault)

    #expect(AppSettings(fileURL: file, workspaces: [workspace]).quickSwitcherHotkey == nil)
    // Saved cleared, so the switcher doesn't take the combo once the workspace lets it go.
    #expect(AppSettings(fileURL: file, workspaces: []).quickSwitcherHotkey == nil)
  }

  @Test func `a saved quick switcher hotkey stays even when a workspace holds it`() throws {
    try write(#"{"quickSwitcherHotkey": {"keyCode": 49, "modifiers": 6144, "key": "Space"}}"#)
    let workspace = Workspace(name: "Acme", icon: "briefcase", hotkey: .quickSwitcherDefault)

    #expect(
      AppSettings(fileURL: file, workspaces: [workspace]).quickSwitcherHotkey
        == .quickSwitcherDefault)
  }

  @Test(arguments: ["not json", "[]"])
  func `a file that isn't a JSON object is kept aside and never overwritten`(text: String) throws {
    try write(text)

    let settings = AppSettings(fileURL: file, workspaces: [])
    settings.showsActiveWorkspaceInMenuBar = true

    let folder = file.deletingLastPathComponent()
    let aside = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasPrefix("settings-unreadable-") }
    #expect(aside.count == 1)
    #expect(
      try String(contentsOf: folder.appending(path: try #require(aside.first)), encoding: .utf8)
        == text)
    #expect(AppSettings(fileURL: file, workspaces: []).showsActiveWorkspaceInMenuBar)
  }

  @Test func `a test run keeps off the real file`() {
    #expect(!AppSettings.defaultFileURL.path.hasPrefix(URL.applicationSupportDirectory.path))
  }
}
