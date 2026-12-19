import Foundation
import Observation
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "settings")

/// App-wide settings and the JSON file beside the workspaces they live in
/// (`docs/decisions/0008-app-settings-in-their-own-file.md`). Every change saves the whole file,
/// so a key this build doesn't know is dropped on the next save.
@Observable @MainActor
final class AppSettings {
  var showsActiveWorkspaceInMenuBar: Bool {
    didSet { save() }
  }
  /// Off, Slashie runs from the menu bar alone.
  var showsInDock: Bool {
    didSet { save() }
  }
  /// What opening a workspace does to the others, unless the workspace overrides it.
  var switchBehavior: SwitchBehavior {
    didSet { save() }
  }
  /// Nil once cleared.
  var quickSwitcherHotkey: Hotkey? {
    didSet { save() }
  }
  /// Set once onboarding is finished, skipped or closed, or once a launch finds the workspaces
  /// file unreadable or holding a workspace; onboarding doesn't show at launch again.
  var onboardingCompleted: Bool {
    didSet { save() }
  }
  /// The version whose What's New was last shown, or recorded without showing.
  var lastSeenVersion: String? {
    didSet { save() }
  }

  @ObservationIgnored private let fileURL: URL

  // Beside the workspaces file, so a test run gets the same throwaway folder.
  static let defaultFileURL = WorkspaceStore.defaultFileURL.deletingLastPathComponent()
    .appending(path: "settings.json")

  fileprivate struct File: Codable {
    var showsActiveWorkspaceInMenuBar = false
    var showsInDock = true
    var switchBehavior = SwitchBehavior.keep
    /// nil when the file has none, or one that can't be decoded; `.some(nil)` once cleared.
    var quickSwitcherHotkey: Hotkey??
    var onboardingCompleted = false
    var lastSeenVersion: String?
  }

  /// `workspaces` are the ones loaded: with no quick switcher hotkey saved, a workspace holding
  /// ⌃⌥Space keeps it.
  init(fileURL: URL = defaultFileURL, workspaces: [Workspace]) {
    self.fileURL = fileURL
    let file = Self.load(fileURL)
    // Set before the switcher existed: saved cleared, so the switcher doesn't take the combo
    // later, once the workspace lets it go.
    let takenByWorkspace =
      file.quickSwitcherHotkey == nil
      && workspaces.contains { $0.hotkey == .quickSwitcherDefault }
    // Before the non-optional settings: once they are set, initialization is complete and an
    // assignment runs didSet, which saves.
    quickSwitcherHotkey =
      file.quickSwitcherHotkey ?? (takenByWorkspace ? nil : .quickSwitcherDefault)
    lastSeenVersion = file.lastSeenVersion
    showsActiveWorkspaceInMenuBar = file.showsActiveWorkspaceInMenuBar
    showsInDock = file.showsInDock
    switchBehavior = file.switchBehavior
    onboardingCompleted = file.onboardingCompleted
    if takenByWorkspace { save() }
  }

  // Static so the initial assignment skips didSet: loading never writes the file.
  private static func load(_ fileURL: URL) -> File {
    do {
      return try JSONDecoder().decode(File.self, from: Data(contentsOf: fileURL))
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return File()
    } catch {
      log.error("Could not read \(fileURL.path, privacy: .public): \(error)")
      _ = WorkspaceStore.keepAside(fileURL)
      return File()
    }
  }

  // ponytail: a failed save only logs; add a notice in Settings if one is ever reported.
  private func save() {
    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
      try encoder.encode(
        File(
          showsActiveWorkspaceInMenuBar: showsActiveWorkspaceInMenuBar,
          showsInDock: showsInDock,
          switchBehavior: switchBehavior,
          quickSwitcherHotkey: .some(quickSwitcherHotkey),
          onboardingCompleted: onboardingCompleted,
          lastSeenVersion: lastSeenVersion)
      )
      .write(to: fileURL, options: .atomic)
    } catch {
      log.error("Could not save settings: \(error)")
    }
  }
}

// In an extension, so File keeps its memberwise initializers.
extension AppSettings.File {
  // A key that is missing or can't be decoded takes its default; only a file that isn't a JSON
  // object throws.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    if let shows = try? container.decode(Bool.self, forKey: .showsActiveWorkspaceInMenuBar) {
      showsActiveWorkspaceInMenuBar = shows
    }
    if let shows = try? container.decode(Bool.self, forKey: .showsInDock) {
      showsInDock = shows
    }
    if let behavior = try? container.decode(SwitchBehavior.self, forKey: .switchBehavior) {
      switchBehavior = behavior
    }
    if (try? container.decodeNil(forKey: .quickSwitcherHotkey)) == true {
      quickSwitcherHotkey = .some(nil)
    } else if let hotkey = try? container.decode(Hotkey.self, forKey: .quickSwitcherHotkey) {
      quickSwitcherHotkey = hotkey
    }
    if let completed = try? container.decode(Bool.self, forKey: .onboardingCompleted) {
      onboardingCompleted = completed
    }
    lastSeenVersion = try? container.decode(String.self, forKey: .lastSeenVersion)
  }
}
