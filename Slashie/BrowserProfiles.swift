import AppKit

enum ChromiumBrowser: String, CaseIterable {
  case chrome = "Google Chrome"
  case brave = "Brave"
  case edge = "Microsoft Edge"

  var bundleIdentifier: String {
    switch self {
    case .chrome: "com.google.Chrome"
    case .brave: "com.brave.Browser"
    case .edge: "com.microsoft.edgemac"
    }
  }

  var localState: URL {
    let folder =
      switch self {
      case .chrome: "Google/Chrome"
      case .brave: "BraveSoftware/Brave-Browser"
      case .edge: "Microsoft Edge"
      }
    return URL.applicationSupportDirectory.appending(path: "\(folder)/Local State")
  }

  var isInstalled: Bool {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) != nil
  }

  /// Browsers whose app is gone but whose profile folder remains are left out: their profiles
  /// can't be opened.
  static func detectInstalled() -> [DetectedBrowser] {
    allCases.compactMap { browser in
      guard
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: browser.bundleIdentifier) != nil,
        let profiles = LocalState.profiles(at: browser.localState)
      else { return nil }
      return DetectedBrowser(browser: browser, profiles: profiles)
    }
  }
}

struct DetectedBrowser {
  let browser: ChromiumBrowser
  let profiles: Result<[BrowserProfile], any Error>
}

struct BrowserProfile: Hashable {
  /// The folder name under the browser's data directory (`Default`, `Profile 2`). Tabs are
  /// opened in a profile by this, not by its display name.
  let directory: String
  let name: String
  let account: String?
}

enum LocalState {
  /// Nil only when the file doesn't exist (the browser was never launched). A file that exists
  /// but can't be opened, its folder included, is a failure, not a missing browser.
  static func profiles(at url: URL) -> Result<[BrowserProfile], any Error>? {
    do {
      return .success(try profiles(from: Data(contentsOf: url)))
    } catch CocoaError.fileReadNoSuchFile {
      return nil
    } catch {
      return .failure(error)
    }
  }

  /// Sorted by directory, so a rescan keeps the order the JSON object doesn't guarantee.
  static func profiles(from data: Data) throws -> [BrowserProfile] {
    try JSONDecoder().decode(File.self, from: data).profile.infoCache
      .map { directory, entry in
        BrowserProfile(
          directory: directory, name: entry.name,
          account: entry.userName?.isEmpty == false ? entry.userName : nil)
      }
      .sorted { $0.directory.localizedStandardCompare($1.directory) == .orderedAscending }
  }

  private struct File: Decodable {
    let profile: Profile
  }

  private struct Profile: Decodable {
    let infoCache: [String: Entry]

    enum CodingKeys: String, CodingKey {
      case infoCache = "info_cache"
    }
  }

  private struct Entry: Decodable {
    let name: String
    // Empty, not absent, for a profile that isn't signed in.
    let userName: String?

    enum CodingKeys: String, CodingKey {
      case name
      case userName = "user_name"
    }
  }
}

enum LocalStateFailure: Equatable {
  /// macOS refuses another app's data to an app without Full Disk Access, with EPERM. A file
  /// mode refusal fails with EACCES instead, which the grant wouldn't fix.
  case needsFullDiskAccess
  case unexpectedFormat
  /// The reason reads as the end of a sentence: first letter lowercased, no final period.
  case other(reason: String)

  init(_ error: any Error) {
    let posix = (error as? CocoaError)?.underlying as? POSIXError
    switch error {
    case CocoaError.fileReadNoPermission where posix?.code == .EPERM: self = .needsFullDiskAccess
    case is DecodingError: self = .unexpectedFormat
    default:
      // Cocoa's own description names the file but drops why it couldn't be opened; the
      // underlying POSIX error carries the why.
      let reason =
        if let posix {
          String(cString: strerror(posix.code.rawValue))
        } else {
          error.localizedDescription
        }
      let sentence = reason.prefix(1).lowercased() + reason.dropFirst()
      self = .other(reason: sentence.hasSuffix(".") ? String(sentence.dropLast()) : sentence)
    }
  }

  /// What Settings › Browser Profiles says about the browser; onboarding shows it too, so it names
  /// where its rescan button is.
  func note(for browser: ChromiumBrowser) -> String {
    switch self {
    case .needsFullDiskAccess:
      "Slashie needs Full Disk Access to read this browser’s profiles."
    case .unexpectedFormat:
      "Couldn’t read its profiles: its Local State file isn’t in the expected format."
    case .other(let reason):
      "Couldn’t read its Local State file: \(reason). Check it in \((browser.localState.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath), then press Rescan Browsers in Settings › Browser Profiles."
    }
  }
}
