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
  /// The workspace selected in the grid, open in the editor, or with its actions shown in the
  /// popover.
  var workspace: String?
  /// The Settings tab, by its title.
  var tab: String?

  enum Window: String, Decodable { case grid, editor, settings, welcome, popover }

  func fileName(isDark: Bool) -> String { "\(name)\(isDark ? "-dark" : "").png" }
}

/// A finished shot, not yet in the release folder.
struct Screenshot {
  let file: URL
  let png: Data
  let width: Int
  let height: Int
}

struct Failure: Error {
  let message: String
  init(_ message: String) { self.message = message }
}

let bundleID = "dev.marksamuelku.Slashie.debug.shots"
let app = URL(filePath: ".build/DerivedData/Build/Products/Debug/Slashie.app")
/// Wide enough for the grid's three columns and the editor's four cards.
let hubSize = CGSize(width: 1100, height: 720)
let shotList = "docs/releases/shots.json"
var isInterrupted = false
/// Held for the whole run: a released source stops reporting its signal.
var interrupts: [DispatchSourceSignal] = []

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

/// Starts a new instance and returns that one, whatever else runs with the same bundle ID.
func launch(home: URL, isDark: Bool) throws -> NSRunningApplication {
  let configuration = NSWorkspace.OpenConfiguration()
  configuration.createsNewApplicationInstance = true
  configuration.activates = false
  configuration.environment = ["CFFIXED_USER_HOME": home.path]
  // Set for this process only, so every release's shots look the same on any Mac: a blue accent,
  // overlay scroll bars, the Welcome animation still, and app icons that match the appearance
  // whatever icon style the person chose. The popover would otherwise take what the person types,
  // and its glass the colours of the windows behind it.
  configuration.arguments = [
    "-AppleAccentColor", "4", "-AppleShowScrollBars", "WhenScrolling", "-reduceMotion", "YES",
    "-popoverLeavesKeys", "YES", "-reduceTransparency", "YES",
    "-AppleIconAppearanceTheme", isDark ? "RegularDark" : "RegularLight",
  ]
  if !isDark { configuration.arguments += ["-NSRequiresAquaSystemAppearance", "YES"] }

  var result: Result<NSRunningApplication, Error>?
  NSWorkspace.shared.openApplication(at: app, configuration: configuration) { slashie, error in
    DispatchQueue.main.async { result = slashie.map { .success($0) } ?? .failure(error!) }
  }
  // Not `wait`, which an interrupt ends: the app would still open, with nothing left to quit it.
  while result == nil { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
  return try result!.get()
}

/// Never by pid: an app that has exited reads -1, and `kill(-1)` kills every process the person owns.
func quit(_ slashie: NSRunningApplication) {
  while !slashie.isTerminated {
    slashie.forceTerminate()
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

/// Puts the app in the state `shot` names and returns the window to capture.
func prepare(_ shot: Shot, in slashie: AXUIElement) throws -> AXUIElement {
  switch shot.window {
  case .grid, .editor:
    guard let workspace = shot.workspace else {
      throw Failure("\(shotList): \(shot.name) needs a workspace.")
    }
    let hub = try window("hub", of: slashie)
    var size = hubSize
    AXUIElementSetAttributeValue(
      hub, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &size)!)
    _ = try wait(for: "the main window to resize. The display may be too small") {
      hub.size == hubSize ? true : nil
    }
    hub.first(kAXButtonRole, named: "All Workspaces")?.press()
    let tile = try wait(for: "the tile \(workspace), named in \(shotList)") {
      hub.first(kAXGroupRole, named: workspace)
    }
    tile.press()
    _ = try wait(for: "\(workspace) to be selected") {
      tile.value(kAXSelectedAttribute) as? Bool == true ? true : nil
    }
    if shot.window == .editor {
      try wait(for: "\(workspace)’s Edit button") {
        tile.first(kAXButtonRole, named: "Edit \(workspace)")
      }.press()
      _ = try wait(for: "\(workspace)’s editor") {
        hub.first(kAXButtonRole, named: "All Workspaces")
      }
    }
    return hub
  case .settings:
    guard let tab = shot.tab else { throw Failure("\(shotList): \(shot.name) needs a tab.") }
    try pressMenuItem("Settings…", of: slashie)
    let settings = try window("com_apple_SwiftUI_Settings_window", of: slashie)
    try wait(for: "the \(tab) tab, named in \(shotList)") {
      settings.first(kAXButtonRole, named: tab)
    }.press()
    _ = try wait(for: "the \(tab) tab to show") {
      settings.string(kAXTitleAttribute) == tab ? true : nil
    }
    return settings
  case .welcome:
    try pressMenuItem("Welcome to Slashie", of: slashie)
    return try window("onboarding", of: slashie)
  case .popover:
    let item = try wait(
      for: "the menu bar item. It isn’t there with an app full screen or the menu bar full"
    ) {
      slashie.value("AXExtrasMenuBar").flatMap {
        ($0 as! AXUIElement).first { $0.string(kAXRoleAttribute) == kAXMenuBarItemRole }
      }
    }
    // Open from an earlier shot: the first press closes it, and it opens again with no row expanded.
    if slashie.windows.contains(where: {
      $0.string(kAXIdentifierAttribute) == "menu-bar-popover"
    }) {
      item.press()
    }
    item.press()
    let popover = try window("menu-bar-popover", of: slashie)
    if let workspace = shot.workspace {
      try wait(for: "the row \(workspace), named in \(shotList)") {
        popover.first(kAXButtonRole, named: "Show Actions for \(workspace)")
      }.press()
      _ = try wait(for: "\(workspace)’s actions") {
        popover.first(kAXButtonRole, named: "Hide Actions for \(workspace)")
      }
    }
    return popover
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
func capture(
  _ window: AXUIElement, of slashie: NSRunningApplication, pid: pid_t, to file: URL
) throws -> CGImage {
  var last: Data?
  let data = try wait(for: "the window to stop changing") { () -> Data? in
    if slashie.isTerminated { throw Failure("Slashie quit before its window was captured.") }
    guard let number = number(of: window, pid: pid) else { return nil }
    guard try run("/usr/sbin/screencapture", ["-x", "-o", "-l\(number)", file.path]) == 0 else {
      throw Failure("screencapture failed.")
    }
    let data = try Data(contentsOf: file)
    defer { last = data }
    return data == last ? data : nil
  }
  guard !slashie.isActive else {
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

/// `image` on a transparent margin with a window shadow. The system's own shadow is left out of the
/// capture: its dithering alone adds about 160 KB.
func render(_ image: CGImage, for file: URL) throws -> Screenshot {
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
  return Screenshot(file: file, png: data, width: width, height: height)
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

/// Launches the app on a fresh copy of the sample data, takes `shots` in one appearance and quits it.
func take(_ shots: [Shot], isDark: Bool, scratch: URL, output: URL) throws -> [Screenshot] {
  let home = scratch.appending(path: UUID().uuidString)
  try FileManager.default.copyItem(at: URL(filePath: "docs/releases/fixture"), to: home)
  // Without the build's own version here, What's New would open over the shots.
  let settings = home.appending(path: "Library/Application Support/Slashie/settings.json")
  var values = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as! [String: Any]
  values["lastSeenVersion"] = Bundle(url: app)?.infoDictionary?["CFBundleShortVersionString"]
  try JSONSerialization.data(withJSONObject: values).write(to: settings)

  let slashie = try launch(home: home, isDark: isDark)
  defer { quit(slashie) }
  // Read once: it turns to -1 when the app exits.
  let pid = slashie.processIdentifier
  guard pid > 0 else { throw Failure("Slashie quit as soon as it opened.") }
  let element = AXUIElementCreateApplication(pid)
  return try shots.map { shot in
    let window = try prepare(shot, in: element)
    let image = try capture(
      window, of: slashie, pid: pid, to: scratch.appending(path: "capture.png"))
    return try render(image, for: output.appending(path: shot.fileName(isDark: isDark)))
  }
}

func takeShots(version: String, scratch: URL) throws {
  let shots: [Shot]
  do {
    shots = try JSONDecoder().decode([Shot].self, from: Data(contentsOf: URL(filePath: shotList)))
  } catch let error as DecodingError {
    throw Failure("\(shotList): \(error)")
  }
  var taken: Set<String> = []
  for file in shots.flatMap({ [$0.fileName(isDark: false), $0.fileName(isDark: true)] }) {
    // Lowercased: a Mac's disk usually ignores case, so Editor.png would replace editor.png.
    guard taken.insert(file.lowercased()).inserted else {
      throw Failure("\(shotList): more than one shot would be saved as \(file). Rename one.")
    }
  }
  let output = URL(filePath: "docs/releases/v\(version)")

  // One instance at a time: two would compete for the sample hotkeys, and the second's editor
  // would say they are taken.
  let screenshots = try [false, true].flatMap {
    try take(shots, isDark: $0, scratch: scratch, output: output)
  }

  // Only once every shot is taken: a run that fails partway would leave new images beside old ones.
  try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
  for screenshot in screenshots {
    try screenshot.png.write(to: screenshot.file)
    print(
      "\(screenshot.file.relativePath)  \(screenshot.width)×\(screenshot.height)  \(screenshot.png.count / 1000) KB"
    )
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
  guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else {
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
  guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome") != nil
  else {
    throw Failure("Install Google Chrome first: the sample browser profiles need it.")
  }

  // Ctrl-C, a kill, a closed terminal and a closed pipe: each would end the script with its
  // Slashie still open, and the next run refuses to start beside it.
  for number in [SIGINT, SIGTERM, SIGHUP, SIGPIPE] {
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
    source.setEventHandler { isInterrupted = true }
    source.resume()
    interrupts.append(source)
  }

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
  fputs("\((error as? Failure)?.message ?? error.localizedDescription)\n", stderr)
  exit(1)
}
