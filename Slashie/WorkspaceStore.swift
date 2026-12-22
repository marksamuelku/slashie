import Foundation
import Observation
import os

private let log = Logger(subsystem: "dev.marksamuelku.Slashie", category: "store")

/// The workspaces and the JSON file they live in. Every change saves the whole file.
@Observable @MainActor
final class WorkspaceStore {
  var workspaces: [Workspace] {
    didSet { save() }
  }
  /// Shown in the hub until dismissed.
  var problem: Problem?

  @ObservationIgnored private let fileURL: URL

  enum Problem: Equatable {
    /// The file could not be read; it was renamed to `keptAs`, or left in place when that is nil.
    case unreadable(keptAs: URL?)
    case saveFailed
  }

  // Tests run hosted in the app, which builds a store at launch: a test run gets a throwaway
  // file, so it never reads the person's workspaces or renames them aside.
  static let defaultFileURL =
    ProcessInfo.processInfo.environment["XCTestBundlePath"] == nil
    ? URL.applicationSupportDirectory.appending(path: "Slashie")
      .appending(path: "workspaces.json")
    : URL.temporaryDirectory.appending(path: UUID().uuidString)
      .appending(path: "workspaces.json")

  init(fileURL: URL = defaultFileURL) {
    self.fileURL = fileURL
    let loaded = Self.load(fileURL)
    workspaces = loaded.workspaces
    problem = loaded.problem
  }

  // Static so the initial assignment skips didSet: loading never writes the file.
  private static func load(_ fileURL: URL) -> (workspaces: [Workspace], problem: Problem?) {
    do {
      let data = try Data(contentsOf: fileURL)
      return (try JSONDecoder().decode([Workspace].self, from: data), nil)
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return ([], nil)
    } catch {
      log.error("Could not read \(fileURL.path, privacy: .public): \(error)")
      return ([], .unreadable(keptAs: keepAside(fileURL)))
    }
  }

  // Renamed rather than left in place, so the next save can't overwrite it. A name already taken
  // (a second unreadable file in the same second) gets a number.
  // ponytail: if the rename itself fails, the next save overwrites the file; it only logs.
  static func keepAside(_ fileURL: URL) -> URL? {
    // Local time: the banner shows the name.
    let stamp = Date.now.formatted(
      Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        .time(includingFractionalSeconds: false).timeSeparator(.omitted))
    let base = "\(fileURL.deletingPathExtension().lastPathComponent)-unreadable-\(stamp)"
    var number = 1
    while true {
      let aside = fileURL.deletingLastPathComponent()
        .appending(path: "\(base)\(number == 1 ? "" : "-\(number)").json")
      do {
        try FileManager.default.moveItem(at: fileURL, to: aside)
        return aside
      } catch CocoaError.fileWriteFileExists {
        number += 1
      } catch {
        log.fault("Could not keep the unreadable file aside: \(error)")
        return nil
      }
    }
  }

  private func save() {
    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
      let encoder = JSONEncoder()
      encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
      try encoder.encode(workspaces).write(to: fileURL, options: .atomic)
      if problem == .saveFailed { problem = nil }
    } catch {
      log.error("Could not save workspaces: \(error)")
      problem = .saveFailed
    }
  }
}
