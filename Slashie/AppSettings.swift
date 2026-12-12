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
  /// What opening a workspace does to the others, unless the workspace overrides it.
  var switchBehavior: SwitchBehavior {
    didSet { save() }
  }

  @ObservationIgnored private let fileURL: URL

  // Beside the workspaces file, so a test run gets the same throwaway folder.
  static let defaultFileURL = WorkspaceStore.defaultFileURL.deletingLastPathComponent()
    .appending(path: "settings.json")

  fileprivate struct File: Codable {
    var showsActiveWorkspaceInMenuBar = false
    var switchBehavior = SwitchBehavior.keep
  }

  init(fileURL: URL = defaultFileURL) {
    self.fileURL = fileURL
    let file = Self.load(fileURL)
    showsActiveWorkspaceInMenuBar = file.showsActiveWorkspaceInMenuBar
    switchBehavior = file.switchBehavior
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
          switchBehavior: switchBehavior)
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
    if let behavior = try? container.decode(SwitchBehavior.self, forKey: .switchBehavior) {
      switchBehavior = behavior
    }
  }
}
