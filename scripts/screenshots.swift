// Captures the shots in docs/releases/shots.json from the Debug build `make build QA=shots` made,
// on the sample data in docs/releases/fixture/, into docs/releases/v<version>/. The person keeps
// using the Mac meanwhile, so the app is never activated and the pointer never moves: everything
// goes through Accessibility bound to the launched process.
//
// Usage: swift scripts/screenshots.swift <x.y.z>, from the repository root.

import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Shot: Decodable {
  let name: String
  let window: Window
  /// The workspace selected in the grid, or open in the editor.
  var workspace: String?
  /// The Settings tab, by its title.
  var tab: String?
  /// What the quick switcher's field holds.
  var query: String?

  enum Window: String, Decodable { case grid, editor, settings, welcome, quickSwitcher }
}

struct Failure: Error {
  let message: String
  init(_ message: String) { self.message = message }
}

let bundleID = "dev.marksamuelku.Slashie.debug.shots"
let app = URL(filePath: ".build/DerivedData/Build/Products/Debug/Slashie.app")
/// Wide enough for the grid's three columns and the editor's four cards.
let hubSize = CGSize(width: 1100, height: 720)
var isInterrupted = false

// MARK: - Processes

@discardableResult func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
  let process = Process()
  process.executableURL = URL(filePath: tool)
  process.arguments = arguments
  process.standardError = FileHandle.nullDevice
  try process.run()
  process.waitUntilExit()
  return process.terminationStatus
}

/// Polls `value` until it gives one. The run loop turns meanwhile: AppKit's list of running apps
/// and the interrupt handler need it.
func wait<T>(for what: String, seconds: Double = 10, _ value: () throws -> T?) throws -> T {
  let deadline = Date(timeIntervalSinceNow: seconds)
  while true {
    if isInterrupted { throw Failure("Interrupted.") }
    if let value = try value() { return value }
    if Date() > deadline { throw Failure("Timed out waiting for \(what).") }
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
  }
}

/// Only this run's: it doesn't start while another's is open.
func running() -> [pid_t] {
  NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier)
}

func launch(home: URL, isDark: Bool) throws -> pid_t {
  // Set for this process only, so every release's shots look the same on any Mac: a blue accent,
  // overlay scroll bars, and the Welcome animation still.
  var arguments = [
    "-n", "-g", "--env", "CFFIXED_USER_HOME=\(home.path)", app.path, "--args",
    "-AppleAccentColor", "4", "-AppleShowScrollBars", "WhenScrolling", "-reduceMotion", "YES",
  ]
  if !isDark { arguments += ["-NSRequiresAquaSystemAppearance", "YES"] }
  guard try run("/usr/bin/open", arguments) == 0 else {
    throw Failure("Could not open \(app.path).")
  }
  return try wait(for: "Slashie to launch") { running().first }
}

func quit() {
  while let pid = running().first {
    kill(pid, SIGKILL)
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
  }
}

// MARK: - Accessibility

extension AXUIElement {
  func value(_ attribute: String) -> AnyObject? {
    var value: AnyObject?
    AXUIElementCopyAttributeValue(self, attribute as CFString, &value)
    return value
  }

  func string(_ attribute: String) -> String? { value(attribute) as? String }

  var windows: [AXUIElement] { value(kAXWindowsAttribute) as? [AXUIElement] ?? [] }

  func first(where matches: (AXUIElement) -> Bool) -> AXUIElement? {
    if matches(self) { return self }
    for child in value(kAXChildrenAttribute) as? [AXUIElement] ?? [] {
      if let match = child.first(where: matches) { return match }
    }
    return nil
  }

  func first(_ role: String, named name: String) -> AXUIElement? {
    first {
      $0.string(kAXRoleAttribute) == role
        && [$0.string(kAXTitleAttribute), $0.string(kAXDescriptionAttribute)].contains(name)
    }
  }

  // The result is ignored: a press that replaces its own button reports an error after it worked.
  // Callers wait for what the press shows.
  func press() { AXUIElementPerformAction(self, kAXPressAction as CFString) }

  var size: CGSize? {
    guard let value = value(kAXSizeAttribute) else { return nil }
    var size = CGSize.zero
    AXValueGetValue(value as! AXValue, .cgSize, &size)
    return size
  }

  var origin: CGPoint? {
    guard let value = value(kAXPositionAttribute) else { return nil }
    var origin = CGPoint.zero
    AXValueGetValue(value as! AXValue, .cgPoint, &origin)
    return origin
  }
}

func window(_ identifier: String, of slashie: AXUIElement) throws -> AXUIElement {
  try wait(for: "the \(identifier) window. With an app full screen it opens on another Space") {
    slashie.windows.first { $0.string(kAXIdentifierAttribute) == identifier }
  }
}

func pressMenuItem(_ title: String, of slashie: AXUIElement) throws {
  try wait(for: "the menu item \(title)") {
    slashie.first(kAXMenuItemRole, named: title)
  }.press()
}

func searchButton(of slashie: AXUIElement) throws -> AXUIElement {
  let hub = try window("hub", of: slashie)
  return try wait(for: "the Search button") { hub.first(kAXButtonRole, named: "Search, ⌘K") }
}

/// Puts the app in the state `shot` names and returns the window to capture.
func prepare(_ shot: Shot, in slashie: AXUIElement) throws -> AXUIElement {
  switch shot.window {
  case .grid, .editor:
    guard let workspace = shot.workspace else { throw Failure("\(shot.name) needs a workspace.") }
    let hub = try window("hub", of: slashie)
    var size = hubSize
    AXUIElementSetAttributeValue(
      hub, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
    _ = try wait(for: "the main window to resize. The display may be too small") {
      hub.size == hubSize ? true : nil
    }
    hub.first(kAXButtonRole, named: "All Workspaces")?.press()
    let tile = try wait(for: "the tile \(workspace)") {
      hub.first(kAXGroupRole, named: workspace)
    }
    tile.press()
    // Only the selected tile has Edit.
    let edit = try wait(for: "\(workspace) to be selected") {
      tile.first(kAXButtonRole, named: "Edit")
    }
    if shot.window == .editor {
      edit.press()
      _ = try wait(for: "\(workspace)’s editor") {
        hub.first(kAXButtonRole, named: "All Workspaces")
      }
    }
    return hub
  case .settings:
    guard let tab = shot.tab else { throw Failure("\(shot.name) needs a tab.") }
    try pressMenuItem("Settings…", of: slashie)
    let settings = try window("com_apple_SwiftUI_Settings_window", of: slashie)
    try wait(for: "the \(tab) tab") { settings.first(kAXButtonRole, named: tab) }.press()
    _ = try wait(for: "the \(tab) tab to show") {
      settings.string(kAXTitleAttribute) == tab ? true : nil
    }
    return settings
  case .welcome:
    try pressMenuItem("Welcome to Slashie", of: slashie)
    return try window("onboarding", of: slashie)
  case .quickSwitcher:
    try searchButton(of: slashie).press()
    let (panel, field) = try wait(for: "the quick switcher") {
      slashie.windows.lazy.filter { $0.string(kAXIdentifierAttribute) != "hub" }
        .compactMap { window in
          window.first { $0.string(kAXRoleAttribute) == kAXTextFieldRole }.map { (window, $0) }
        }.first
    }
    if let query = shot.query {
      // Unfocused, the field shows the text but the results don't follow it.
      AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
      AXUIElementSetAttributeValue(field, kAXValueAttribute as CFString, query as CFString)
    }
    return panel
  }
}

// MARK: - Images

/// The window server's number for `window`, found by its frame among the windows of `pid`.
func number(of window: AXUIElement, pid: pid_t) -> CGWindowID? {
  guard let origin = window.origin, let size = window.size else { return nil }
  let list = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]]
  return list?.first {
    $0[kCGWindowOwnerPID] as? pid_t == pid
      && CGRect(dictionaryRepresentation: $0[kCGWindowBounds] as! CFDictionary)
        == CGRect(origin: origin, size: size)
  }?[kCGWindowNumber] as? CGWindowID
}

/// The window's pixels once it stops changing: two captures in a row that match.
func capture(_ window: AXUIElement, pid: pid_t, to file: URL) throws -> CGImage {
  var last: Data?
  let data = try wait(for: "the window to stop changing") { () -> Data? in
    guard let number = number(of: window, pid: pid) else { return nil }
    guard try run("/usr/sbin/screencapture", ["-x", "-o", "-l\(number)", file.path]) == 0 else {
      throw Failure("screencapture failed.")
    }
    let data = try Data(contentsOf: file)
    defer { last = data }
    return data == last ? data : nil
  }
  guard NSRunningApplication(processIdentifier: pid)?.isActive == false else {
    throw Failure("Slashie came to the front, where its windows look different. Run this again.")
  }
  guard let source = CGImageSourceCreateWithData(data as CFData, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
  else { throw Failure("screencapture wrote no image.") }
  guard let size = window.size, image.width == Int(size.width * 2) else {
    throw Failure("The capture isn’t 2x. Run this with a Retina display as the main one.")
  }
  return image
}

/// Writes `image` on a transparent margin with a window shadow. The system's own shadow is left
/// out of the capture: its dithering alone adds about 160 KB.
func write(_ image: CGImage, to file: URL) throws {
  let margin = 80
  let width = image.width + 2 * margin
  let height = image.height + 2 * margin
  let context = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
    space: image.colorSpace!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  context.setShadow(
    offset: CGSize(width: 0, height: -20), blur: 60, color: CGColor(gray: 0, alpha: 0.4))
  context.draw(image, in: CGRect(x: margin, y: margin, width: image.width, height: image.height))
  var data = try png(context.makeImage()!)
  if data.count > 300_000 {
    // Each colour channel to the nearest multiple of 4: too small a change to notice, and it takes
    // about a fifth off the file.
    let bytes = context.data!.bindMemory(to: UInt8.self, capacity: width * height * 4)
    for pixel in stride(from: 0, to: width * height * 4, by: 4) {
      for channel in pixel..<pixel + 3 {
        // Premultiplied: a channel is never above its alpha.
        bytes[channel] = min(bytes[pixel + 3], UInt8(min(255, (Int(bytes[channel]) + 2) / 4 * 4)))
      }
    }
    data = try png(context.makeImage()!)
  }
  try data.write(to: file)
  print("\(file.relativePath)  \(width)×\(height)  \(data.count / 1000) KB")
}

func png(_ image: CGImage) throws -> Data {
  let data = NSMutableData()
  let destination = CGImageDestinationCreateWithData(
    data, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(destination, image, nil)
  guard CGImageDestinationFinalize(destination) else { throw Failure("Could not encode a PNG.") }
  return data as Data
}

// MARK: - The run

func idleSeconds() -> TimeInterval {
  CGEventSource.secondsSinceLastEventType(
    .hidSystemState, eventType: CGEventType(rawValue: ~0)!)
}

/// Launches the app on a fresh copy of the sample data, takes `shots` in one appearance and quits it.
func take(_ shots: [Shot], isDark: Bool, scratch: URL, output: URL) throws {
  let home = scratch.appending(path: UUID().uuidString)
  try FileManager.default.copyItem(at: URL(filePath: "docs/releases/fixture"), to: home)
  // Without the build's own version here, What's New would open over the shots.
  let settings = home.appending(path: "Library/Application Support/Slashie/settings.json")
  var values = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as! [String: Any]
  values["lastSeenVersion"] = Bundle(url: app)?.infoDictionary?["CFBundleShortVersionString"]
  try JSONSerialization.data(withJSONObject: values).write(to: settings)

  defer { quit() }
  let pid = try launch(home: home, isDark: isDark)
  let slashie = AXUIElementCreateApplication(pid)
  for shot in shots {
    if shot.window == .quickSwitcher {
      // The panel takes the keys from the app the person is typing in.
      print("Leave the keyboard and mouse alone: the quick switcher opens after 10 seconds.")
      _ = try wait(for: "10 seconds with no input", seconds: 300) {
        idleSeconds() > 10 ? true : nil
      }
    }
    let start = Date()
    let window = try prepare(shot, in: slashie)
    let image = try capture(window, pid: pid, to: scratch.appending(path: "capture.png"))
    if shot.window == .quickSwitcher {
      // Typing changes the query, and the pointer moving over the panel changes the selected row.
      guard idleSeconds() > Date().timeIntervalSince(start) else {
        throw Failure(
          "The keyboard or mouse was used with the quick switcher open. Run this again.")
      }
      // Pressed again, Search closes the panel, which holds the keyboard until then.
      try searchButton(of: slashie).press()
    }
    try write(image, to: output.appending(path: "\(shot.name)\(isDark ? "-dark" : "").png"))
  }
}

func takeShots(version: String, scratch: URL) throws {
  let shots = try JSONDecoder().decode(
    [Shot].self, from: Data(contentsOf: URL(filePath: "docs/releases/shots.json")))
  let output = URL(filePath: "docs/releases/v\(version)")
  try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

  // One instance at a time: two would compete for the sample hotkeys, and the second's editor
  // would say they are taken.
  for isDark in [false, true] {
    try take(
      shots.filter { $0.window != .quickSwitcher }, isDark: isDark, scratch: scratch,
      output: output)
  }
  let switcher = shots.filter { $0.window == .quickSwitcher }
  for isDark in [false, true] where !switcher.isEmpty {
    try take(switcher, isDark: isDark, scratch: scratch, output: output)
  }
}

func main() throws {
  guard CommandLine.arguments.count == 2,
    case let version = CommandLine.arguments[1],
    version.wholeMatch(of: #/\d+\.\d+\.\d+/#) != nil
  else { throw Failure("Usage: make screenshots VERSION=<x.y.z>") }
  // `make test` leaves a build with the shared ID here, whose defaults aren't ours to clear.
  guard Bundle(url: app)?.bundleIdentifier == bundleID else {
    throw Failure("\(app.path) isn’t \(bundleID). Run make build QA=shots first.")
  }
  guard running().isEmpty else {
    throw Failure("Another run’s Slashie (\(bundleID)) is still open. Quit it first.")
  }
  guard AXIsProcessTrusted(), CGPreflightScreenCaptureAccess() else {
    throw Failure(
      "Give your terminal Accessibility and Screen Recording in System Settings › Privacy & Security."
    )
  }
  // A process can ask for light on a dark Mac, but not the other way round.
  guard UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark" else {
    throw Failure("Turn on Dark in System Settings › Appearance first: the dark shots need it.")
  }

  signal(SIGINT, SIG_IGN)
  let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
  interrupt.setEventHandler { isInterrupted = true }
  interrupt.resume()

  let scratch = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
  try run("/usr/bin/defaults", ["delete", bundleID])
  let result = Result { try takeShots(version: version, scratch: scratch) }
  try run("/usr/bin/defaults", ["delete", bundleID])
  try FileManager.default.removeItem(at: scratch)
  try result.get()
}

do {
  try main()
} catch {
  FileHandle.standardError.write(
    Data("\((error as? Failure)?.message ?? error.localizedDescription)\n".utf8))
  exit(1)
}
